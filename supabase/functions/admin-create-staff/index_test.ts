import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { checkNewAccount, handler } from "./index.ts";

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
      body: JSON.stringify({ username: "siti_1", password: "longenough" }),
    }),
  );
  assertEquals(res.status, 403);
});

Deno.test("a plain lowercase username and an 8+ character password are accepted", () => {
  assertEquals(checkNewAccount("siti_1", "longenough"), null);
});

Deno.test("a dotted username is refused, since it would break the account email rule", () => {
  assertEquals(
    checkNewAccount("adam.zackery", "longenough"),
    "Username: 3 to 30 letters, digits or underscores, no spaces",
  );
});

Deno.test("a password under 8 characters is refused", () => {
  assertEquals(checkNewAccount("siti", "short"), "Password must be at least 8 characters");
});
