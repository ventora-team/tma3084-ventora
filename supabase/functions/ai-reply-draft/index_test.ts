import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  extractText,
  formatMenuContext,
  handler,
  looksLikeComplaint,
  stripFinancialNumbers,
  stripNames,
  stripPhoneNumbers,
  stripSensitiveData,
} from "./index.ts";

Deno.env.set("SUPABASE_URL", "http://db");
Deno.env.set("SUPABASE_ANON_KEY", "anon");

// Fake network: is_staff answers `staff`, use_ai_quota answers `quota`,
// products answers `menu`, Gemini answers `gemini`.
const calls: string[] = [];
const geminiBodies: string[] = [];
function fakeFetch(
  staff: Response,
  gemini?: Response,
  quota: Response | Error = new Response("true"),
  menu: Response = new Response("[]"),
) {
  const real = globalThis.fetch;
  calls.length = 0;
  geminiBodies.length = 0;
  globalThis.fetch = ((url: string, init?: RequestInit) => {
    const target = String(url);
    calls.push(target);
    if (target.includes("is_staff")) return Promise.resolve(staff);
    if (target.includes("use_ai_quota")) {
      return quota instanceof Error ? Promise.reject(quota) : Promise.resolve(quota);
    }
    if (target.includes("/rest/v1/products")) return Promise.resolve(menu);
    if (init?.body) geminiBodies.push(String(init.body));
    return Promise.resolve(gemini!);
  }) as typeof fetch;
  return () => (globalThis.fetch = real);
}
const staffReq = (body = "{}") =>
  new Request("http://x", { method: "POST", body, headers: { Authorization: "Bearer user-token" } });

Deno.test("extractText joins parts and copes with empty answers", () => {
  assertEquals(extractText({ candidates: [{ content: { parts: [{ text: "Hi " }, { text: "there" }] } }] }), "Hi there");
  assertEquals(extractText({}), "");
});

Deno.test("stripFinancialNumbers redacts amounts and keeps cake details", () => {
  assertEquals(
    stripFinancialNumbers("I paid RM 50.00 deposit 30% for 6 inch chocolate cake on Saturday, balance 100"),
    "I paid [amount] deposit [amount] for 6 inch chocolate cake on Saturday, balance [amount]",
  );
  assertEquals(
    stripFinancialNumbers("Do you have 2 boxes of cupcakes?"),
    "Do you have 2 boxes of cupcakes?",
  );
});

Deno.test("stripPhoneNumbers, stripNames, and stripSensitiveData redact PII", () => {
  assertEquals(
    stripPhoneNumbers("Call +60 12-345 6789, +60123456789, 011-2233 4455, or 082-123456"),
    "Call [phone], [phone], [phone], or [phone]",
  );
  assertEquals(
    stripNames("My name is Siti Aisyah. Nama saya Ahmad."),
    "My name is [name]. Nama saya [name].",
  );
  assertEquals(
    stripNames("I am looking for chocolate cake."),
    "I am looking for chocolate cake.",
  );
  assertEquals(
    stripSensitiveData("My name is Ali, phone 012-3456789, paid RM 50."),
    "My name is [name], phone [phone], paid [amount].",
  );
});

Deno.test("complaint messages are rejected before quota or Gemini calls unless released", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  assertEquals(looksLikeComplaint("The cake was spoiled and I want a refund"), true);
  assertEquals(looksLikeComplaint("Kek basi, sangat kecewa"), true);
  assertEquals(looksLikeComplaint("Got chocolate cake today?"), false);

  const restore = fakeFetch(new Response("true"), new Response("must not be called"));
  try {
    const res = await handler(staffReq('{"question":"The cake arrived spoiled"}'));
    assertEquals(res.status, 422);
    assertEquals((await res.json()).reason, "complaint");
    assertEquals(calls.some((u) => u.includes("use_ai_quota")), false);
    assertEquals(calls.some((u) => u.includes("generativelanguage")), false);
  } finally { restore(); }

  const restore2 = fakeFetch(
    new Response("true"),
    new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: "Happy to help!" }] } }] })),
  );
  try {
    const res = await handler(staffReq('{"question":"My pickup was late, can I collect at 5pm?","released":true}'));
    assertEquals(res.status, 200);
    assertEquals((await res.json()).draft, "Happy to help!");
  } finally { restore2(); }
});

Deno.test("formatMenuContext separates available and sold-out items", () => {
  const text = formatMenuContext([
    { name: "Pandan Cake", available: true, sizes: ["6 inch", "8 inch"] },
    { name: "Limited Cake", available: false },
  ]);
  assertStringIncludes(text, "Available now: Pandan Cake (6 inch, 8 inch).");
  assertStringIncludes(text, "Sold out / unavailable (do NOT offer): Limited Cake.");
});

Deno.test("no login token is refused", async () => {
  const res = await handler(new Request("http://x", { method: "POST", body: "{}" }));
  assertEquals(res.status, 401);
});

Deno.test("anon key or inactive account is refused", async () => {
  const restore = fakeFetch(new Response('{"message":"permission denied"}', { status: 401 }));
  try {
    assertEquals((await handler(staffReq())).status, 401);
  } finally { restore(); }
  const restore2 = fakeFetch(new Response("false"));
  try {
    assertEquals((await handler(staffReq())).status, 401);
  } finally { restore2(); }
});

Deno.test("missing key gives a clear error, not a crash", async () => {
  Deno.env.delete("GEMINI_API_KEY");
  const restore = fakeFetch(new Response("true"));
  try {
    assertEquals((await handler(staffReq())).status, 500);
  } finally { restore(); }
});

Deno.test("Gemini failure becomes a template fallback message", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const restore = fakeFetch(new Response("true"), new Response("quota", { status: 429 }));
  try {
    const res = await handler(staffReq('{"question":"hi"}'));
    assertEquals(res.status, 502);
    assertEquals((await res.json()).status, 429);
  } finally { restore(); }
});

Deno.test("staff gets a draft with menu context and redacted numbers", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const menuRows = JSON.stringify([
    { name: "Chocolate Cake", available: true, product_sizes: [{ label: "6 inch" }] },
    { name: "Seasonal Tart", available: false, product_sizes: [] },
  ]);
  const restore = fakeFetch(
    new Response("true"),
    new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: "Yes, we do!" }] } }] })),
    new Response("true"),
    new Response(menuRows),
  );
  try {
    const res = await handler(staffReq('{"question":"Already paid RM 30, got Chocolate Cake?"}'));
    assertEquals((await res.json()).draft, "Yes, we do!");
    assertStringIncludes(geminiBodies[0], "Available now: Chocolate Cake (6 inch).");
    assertStringIncludes(geminiBodies[0], "Sold out / unavailable (do NOT offer): Seasonal Tart.");
    assertStringIncludes(geminiBodies[0], "Already paid [amount], got Chocolate Cake?");
    assertEquals(geminiBodies[0].includes("RM 30"), false);
  } finally { restore(); }
});

Deno.test("Gemini hang or network error becomes the template fallback", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const real = globalThis.fetch;
  globalThis.fetch = ((url: string) => {
    const target = String(url);
    if (target.includes("/rpc/")) return Promise.resolve(new Response("true"));
    if (target.includes("/rest/v1/products")) return Promise.resolve(new Response("[]"));
    return Promise.reject(new DOMException("timed out", "TimeoutError"));
  }) as typeof fetch;
  try {
    const res = await handler(staffReq());
    assertEquals(res.status, 502);
    assertEquals((await res.json()).reason, "timeout");
  } finally { globalThis.fetch = real; }
});

Deno.test("language=ms instructs Gemini to reply in Bahasa Melayu", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const restore = fakeFetch(
    new Response("true"),
    new Response(JSON.stringify({ candidates: [{ content: { parts: [{ text: "Ya, ada!" }] } }] })),
  );
  try {
    const res = await handler(staffReq('{"question":"Ada kek coklat?","language":"ms"}'));
    assertEquals((await res.json()).draft, "Ya, ada!");
    assertStringIncludes(geminiBodies[0], "Reply in polite Bahasa Melayu.");
  } finally { restore(); }
});

Deno.test("only POST is allowed", async () => {
  assertEquals((await handler(new Request("http://x"))).status, 405);
});

Deno.test("empty Gemini answer becomes the template fallback", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const restore = fakeFetch(new Response("true"), new Response(JSON.stringify({ candidates: [] })));
  try {
    assertEquals((await handler(staffReq())).status, 502);
  } finally { restore(); }
});

Deno.test("daily cap used up: template fallback and Gemini is not called", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const restore = fakeFetch(new Response("true"), new Response("must not be used"), new Response("false"));
  try {
    const res = await handler(staffReq());
    assertEquals(res.status, 502);
    assertEquals((await res.json()).reason, "daily_limit");
    assertEquals(calls.some((u) => u.includes("generativelanguage")), false);
  } finally { restore(); }
});

Deno.test("cap check failing also falls back to templates", async () => {
  Deno.env.set("GEMINI_API_KEY", "test");
  const restore = fakeFetch(new Response("true"), new Response("must not be used"), new Error("network"));
  try {
    assertEquals((await handler(staffReq())).status, 502);
    assertEquals(calls.some((u) => u.includes("generativelanguage")), false);
  } finally { restore(); }
});

Deno.test("browser pre-check is allowed and answers carry the CORS header", async () => {
  const pre = await handler(new Request("http://x", { method: "OPTIONS" }));
  assertEquals(pre.status, 200);
  assertEquals(pre.headers.get("Access-Control-Allow-Origin"), "*");
  const res = await handler(new Request("http://x", { method: "POST", body: "{}" }));
  assertEquals(res.status, 401);
  assertEquals((await res.json()).reason, "unauthorized");
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
});
