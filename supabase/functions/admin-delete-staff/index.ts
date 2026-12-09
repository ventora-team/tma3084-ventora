import { createClient } from "npm:@supabase/supabase-js@2";

const json = (status: number, body: unknown) =>
      new Response(JSON.stringify(body), {
            status,
            headers: { "Content-Type": "application/json" },
      });

Deno.serve(async (req) => {
      if (req.method !== "POST") {
            return json(405, { error: "Method not allowed" });
      }

      const url = Deno.env.get("SUPABASE_URL")!;
      const anonKey = Deno.env.get("SUPABASE_ANON_KEY")!;
      const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
      const authHeader = req.headers.get("Authorization") ?? "";

      // Identify the caller from their own token.
      const userClient = createClient(url, anonKey, {
            global: { headers: { Authorization: authHeader } },
      });
      // Service client for privileged work. Server-side only.
      const admin = createClient(url, serviceKey);

      const {
            data: { user },
            error: userErr,
      } = await userClient.auth.getUser();
      if (userErr || !user) {
            return json(401, { error: "Not signed in" });
      }

      // Owner only. Admins cannot remove accounts.
      const { data: caller } = await admin
            .from("profiles")
            .select("role, active")
            .eq("id", user.id)
            .maybeSingle();
      if (!caller || caller.role !== "owner" || caller.active !== true) {
            return json(403, { error: "Only the owner can remove accounts" });
      }

      let body: { user_id?: unknown };
      try {
            body = await req.json();
      } catch {
            return json(400, { error: "Invalid JSON" });
      }
      const targetId = body.user_id;
      if (typeof targetId !== "string" || targetId.length === 0) {
            return json(400, { error: "user_id is required" });
      }
      if (targetId === user.id) {
            return json(409, { error: "You cannot remove your own account" });
      }

      const { data: target } = await admin
            .from("profiles")
            .select("id, username, role")
            .eq("id", targetId)
            .maybeSingle();
      if (!target) {
            return json(404, { error: "Account not found" });
      }
      if (target.role === "owner") {
            return json(409, { error: "The owner account cannot be removed" });
      }

      // Delete first. Only log once the account is actually gone.
      const { error: delErr } = await admin.auth.admin.deleteUser(targetId);
      if (delErr) {
            return json(500, { error: "Removal failed. The account may have activity history." });
      }

      // The log row's actor is the owner (still present), so this insert is safe.
      const { error: logErr } = await admin.from("activity_log").insert({
            actor_id: user.id,
            event_type: "account",
            summary: `Removed account ${target.username}`,
      });
      if (logErr) {
            // Account is removed but not logged. Report it so it can be recorded by hand.
            return json(500, { error: "Account removed, but the removal could not be logged." });
      }

      return json(200, { ok: true });
});