import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { blockedReason, handler, needsRevoke } from "./index.ts";


Deno.test("OPTIONS answers with CORS headers", async () => {
  const res = await handler(new Request("http://localhost/", { method: "OPTIONS" }));
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
});

Deno.test("GET is refused with 405", async () => {
  const res = await handler(new Request("http://localhost/", { method: "GET" }));
  assertEquals(res.status, 405);
});

Deno.test("no login token is refused with 403", async () => {
  const res = await handler(
    new Request("http://localhost/", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ user_id: "abc", active: false }),
    }),
  );
  assertEquals(res.status, 403);
});

Deno.test("the owner account cannot be deactivated", () => {
  assertEquals(blockedReason("owner", false), "The owner account cannot be deactivated");
});

Deno.test("the owner can stay active, and staff can be deactivated", () => {
  assertEquals(blockedReason("owner", true), null);
  assertEquals(blockedReason("staff", false), null);
});

Deno.test("a deactivation revokes sessions, a reactivation does not", () => {
  assertEquals(needsRevoke(false), true);
  assertEquals(needsRevoke(true), false);
});