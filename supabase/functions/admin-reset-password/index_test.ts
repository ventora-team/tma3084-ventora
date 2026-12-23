import { assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { checkTemporaryPassword, handler } from "./index.ts";

Deno.test("OPTIONS answers with CORS headers", async () => {
  const res = await handler(new Request("http://localhost/", { method: "OPTIONS" }));
  assertEquals(res.status, 200);
  assertEquals(res.headers.get("Access-Control-Allow-Origin"), "*");
});

Deno.test("GET is refused with 405", async () => {
  const res = await handler(new Request("http://localhost/", { method: "GET" }));
  assertEquals(res.status, 405);
});

Deno.test("a call without a signed-in user is refused with 403", async () => {
  const res = await handler(
    new Request("http://localhost/", { method: "POST", body: "{}" }),
  );
  assertEquals(res.status, 403);
});

Deno.test("temporary password must be at least 8 characters", () => {
  assertEquals(checkTemporaryPassword("short"), "Password must be at least 8 characters");
  assertEquals(checkTemporaryPassword("eightchr"), null);
});
