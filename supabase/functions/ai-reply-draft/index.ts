// Drafts customer replies via Google Gemini. The key lives only in Supabase secrets:
//   supabase secrets set GEMINI_API_KEY=...
// Supabase's verify_jwt also lets the public anon key through, so the function itself
// checks that the caller is an active staff member before using the AI quota.

// Pinned, not "-latest": on 17 Nov "gemini-flash-latest" moved to a slower model that hung for
// free-tier keys (503 after 20+ s), while the lite models answered in about 1.5 s.
const GEMINI_URL =
  "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent";

export interface MenuEntry {
  name: string;
  category?: string;
  available: boolean;
  sizes?: string[];
}

export function extractText(body: unknown): string {
  // deno-lint-ignore no-explicit-any
  const parts = (body as any)?.candidates?.[0]?.content?.parts ?? [];
  return parts.map((p: { text?: string }) => p.text ?? "").join("").trim();
}

// Financial numbers (currency amounts, deposits, payments, balances) never go to Gemini (AI-02).
export function stripFinancialNumbers(text: string): string {
  return text
    .replace(/\b(?:RM|MYR)\s*\d+(?:[.,]\d+)?/gi, "[amount]")
    .replace(/\$\s*\d+(?:[.,]\d+)?/g, "[amount]")
    .replace(
      /\b(deposit|payment|paid|balance|total|price|refund)\b([^.\n]{0,20}?)\d+(?:[.,]\d+)?%?/gi,
      "$1$2[amount]",
    );
}

// Malaysian phone numbers never go to Gemini (A3, NFR-AI-04).
export function stripPhoneNumbers(text: string): string {
  return text.replace(
    /(?:\+?60[\s\-]?|0)(?:1\d[\s\-]?\d{3,4}[\s\-]?\d{4}|[3-9]\d?[\s\-]?\d{3,4}[\s\-]?\d{3,4})\b/g,
    "[phone]",
  );
}

// Self-introduced customer names never go to Gemini (A3, NFR-AI-04).
export function stripNames(text: string): string {
  return text.replace(
    /\b([Mm]y name is|[Nn]ama saya|I am|I'm|i am|i'm|[Tt]his is)\s+([A-Z][a-z]+(?:\s+(?:bin|binti|a\/l|a\/p)\s+[A-Z][a-z]+|\s+[A-Z][a-z]+){0,2})/g,
    "$1 [name]",
  );
}

// Complaint keywords (EN/BM). Complaints never go to Gemini unless explicitly released (FR-AI-02).
const COMPLAINT_WORDS =
  /\b(complain\w*|refund|wrong|late|rude|disappointed|terrible|spoil\w*|aduan|rosak|salah|lambat|kecewa|teruk|basi)\b/i;

export function looksLikeComplaint(text: string): boolean {
  return COMPLAINT_WORDS.test(text);
}

export function stripSensitiveData(text: string): string {
  return stripFinancialNumbers(stripPhoneNumbers(stripNames(text)));
}

export function formatMenuContext(items: MenuEntry[]): string {
  if (items.length === 0) return "";
  const available: string[] = [];
  const soldOut: string[] = [];
  for (const item of items) {
    const name = item.name.trim();
    if (!name) continue;
    const sizes = item.sizes && item.sizes.length > 0 ? ` (${item.sizes.join(", ")})` : "";
    const label = `${name}${sizes}`;
    if (item.available) available.push(label);
    else soldOut.push(label);
  }
  const parts: string[] = [];
  if (available.length > 0) parts.push(`Available now: ${available.join("; ")}.`);
  if (soldOut.length > 0) parts.push(`Sold out / unavailable (do NOT offer): ${soldOut.join("; ")}.`);
  return parts.join(" ");
}

// Reads current menu items and availability from Supabase without prices.
async function fetchMenuFromDb(req: Request): Promise<MenuEntry[]> {
  const auth = req.headers.get("Authorization");
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!auth || !url || !anon) return [];
  try {
    const res = await fetch(
      `${url}/rest/v1/products?select=name,category,available,product_sizes(label)&order=name`,
      {
        headers: { Authorization: auth, apikey: anon },
        signal: AbortSignal.timeout(2_000),
      },
    );
    if (!res.ok) return [];
    const rows = await res.json();
    if (!Array.isArray(rows)) return [];
    return rows
      .filter((r) => typeof r?.name === "string")
      .map((r) => ({
        name: r.name,
        category: typeof r.category === "string" ? r.category : "",
        available: r.available !== false,
        sizes: Array.isArray(r.product_sizes)
          ? r.product_sizes
            .map((s: { label?: unknown }) => (typeof s?.label === "string" ? s.label : ""))
            .filter(Boolean)
          : [],
      }));
  } catch {
    return [];
  }
}

function parseFallbackMenu(raw: unknown): MenuEntry[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .filter((r) => typeof r?.name === "string")
    .slice(0, 50)
    .map((r) => ({
      name: String(r.name).slice(0, 80),
      category: typeof r.category === "string" ? r.category.slice(0, 40) : "",
      available: r.available !== false,
    }));
}

// Calls a database function with the caller's own token and answers true only if it returns true.
// The anon key gets "permission denied", so it fails here too.
async function dbSaysTrue(req: Request, fn: string): Promise<boolean> {
  const auth = req.headers.get("Authorization");
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!auth || !url || !anon) return false;
  const res = await fetch(`${url}/rest/v1/rpc/${fn}`, {
    method: "POST",
    headers: { Authorization: auth, apikey: anon, "Content-Type": "application/json" },
    body: "{}",
    signal: AbortSignal.timeout(3_000),
  });
  const ok = res.ok && (await res.json()) === true;
  console.log(fn, res.status, ok);
  return ok;
}

// True only for active staff.
export const isActiveStaff = (req: Request) => dbSaysTrue(req, "is_staff");

// Counts this request against the shop's daily cap (100, set in the database); false once it is used up.
export const useAiQuota = (req: Request) => dbSaysTrue(req, "use_ai_quota");

// The Flutter web build runs in a browser, which asks first with OPTIONS and needs these headers.
// Safe to allow any site: every POST still needs an active staff member's own login token.
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

export async function handler(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);
  try {
    if (!(await isActiveStaff(req))) {
      return json({ error: "Staff login required", reason: "unauthorized" }, 401);
    }
  } catch (e) {
    console.error("staff check failed", e);
    return json({ error: "Could not check login, try again", reason: "unavailable" }, 503);
  }
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) return json({ error: "GEMINI_API_KEY is not set" }, 500);

  const body = await req.json().catch(() => ({}));
  const rawQuestion = typeof body.question === "string" && body.question.trim()
    ? body.question.slice(0, 1000)
    : "Hi, do you have chocolate cake today?";
  const released = body.released === true;
  if (!released && looksLikeComplaint(rawQuestion)) {
    return json(
      { error: "Complaints are handled by the owner, not the AI.", reason: "complaint" },
      422,
    );
  }

  // If the count cannot be checked, play safe and send staff to the templates.
  const underCap = await useAiQuota(req).catch((e) => {
    console.error("quota check failed", e);
    return false;
  });
  if (!underCap) return json({ error: "AI is unavailable, use a template reply", reason: "daily_limit" }, 502);

  const question = stripSensitiveData(rawQuestion);
  const language: "en" | "ms" = body.language === "ms" ? "ms" : "en";

  const dbMenu = await fetchMenuFromDb(req);
  const menu = dbMenu.length > 0 ? dbMenu : parseFallbackMenu(body.menu);
  const menuContext = formatMenuContext(menu);
  const languageRule = language === "ms"
    ? "Reply in polite Bahasa Melayu."
    : "Reply in polite English.";
  const instruction = [
    "You draft short, polite replies for staff at Mawar Cake House, a halal cake shop. Staff check every reply before sending. Never invent prices or stock.",
    languageRule,
    menuContext,
  ].filter(Boolean).join(" ");

  // Keep total time within NFR-01 (10 s) so slow responses fall back to templates.
  let res: Response;
  try {
    res = await fetch(GEMINI_URL, {
      signal: AbortSignal.timeout(7_500),
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify({
        systemInstruction: {
          parts: [{ text: instruction }],
        },
        contents: [{ role: "user", parts: [{ text: question }] }],
      }),
    });
  } catch (e) {
    console.error("Gemini timeout or network error", e);
    const isTimeout = e instanceof DOMException &&
      (e.name === "TimeoutError" || e.name === "AbortError");
    return json(
      { error: "AI is unavailable, use a template reply", reason: isTimeout ? "timeout" : "unavailable", status: 0 },
      502,
    );
  }
  console.log("Gemini answered", res.status);

  if (!res.ok) {
    // Never pass Google's raw error back: it can echo request details.
    console.error("Gemini error", res.status, await res.text());
    return json({ error: "AI is unavailable, use a template reply", reason: "unavailable", status: res.status }, 502);
  }
  const draft = extractText(await res.json());
  // Gemini can answer 200 with no text (for example a safety block): treat it like an outage.
  if (!draft) return json({ error: "AI is unavailable, use a template reply", reason: "unavailable", status: 200 }, 502);
  return json({ question, draft });
}

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), { status, headers: { ...CORS, "Content-Type": "application/json" } });
}

if (import.meta.main) Deno.serve(handler);
