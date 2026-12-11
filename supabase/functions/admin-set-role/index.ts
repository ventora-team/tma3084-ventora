import { createClient } from "npm:@supabase/supabase-js@2";

const ROLES = ["staff", "admin"];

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

      // The caller's own token. Used for the role change so the database rules see the owner.
      const userClient = createClient(url, anonKey, {
            global: { headers: { Authorization: authHeader } },
      });
      // Service client, server-side only. Used for reads and the activity log.
      const admin = createClient(url, serviceKey);

      const {
            data: { user },
            error: userErr,
      } = await userClient.auth.getUser();
      if (userErr || !user) {
            return json(401, { error: "Not signed in" });
      }

      // Owner only. Checked by role itself, because is_owner() also covers admin.
      const { data: caller } = await admin
            .from("profiles")
            .select("username, role, active")
            .eq("id", user.id)
            .maybeSingle();
      if (!caller || caller.role !== "owner" || caller.active !== true) {
            return json(403, { error: "Only the owner can change roles" });
      }

      let body: { user_id?: unknown; role?: unknown };
      try {
            body = await req.json();
      } catch {
            return json(400, { error: "Invalid JSON" });
      }
      const targetId = body.user_id;
      const newRole = body.role;
      if (typeof targetId !== "string" || targetId.length === 0) {
            return json(400, { error: "user_id is required" });
      }
      if (typeof newRole !== "string" || !ROLES.includes(newRole)) {
            return json(400, { error: "Role must be staff or admin" });
      }
      if (targetId === user.id) {
            return json(409, { error: "You cannot change your own role" });
      }

      const { data: target } = await admin
            .from("profiles")
            .select("username, role")
            .eq("id", targetId)
            .maybeSingle();
      if (!target) {
            return json(404, { error: "Account not found" });
      }
      if (target.role === "owner") {
            return json(409, { error: "The owner role cannot be changed" });
      }
      if (target.role === newRole) {
            return json(200, { ok: true, role: newRole, unchanged: true });
      }

      // Change the role as the owner, so the trigger and RLS check the owner (auth.uid()).
      const { error: updErr } = await userClient
            .from("profiles")
            .update({ role: newRole })
            .eq("id", targetId);
      if (updErr) {
            return json(500, { error: "Could not change role" });
      }

      const { error: logErr } = await admin.from("activity_log").insert({
            actor_id: user.id,
            actor_username: caller.username,
            target_id: targetId,
            target_username: target.username,
            event_type: "account",
            summary: `Changed ${target.username} from ${target.role} to ${newRole}`,
      });
      if (logErr) {
            // Undo the change so the role and the log never disagree.
            await userClient.from("profiles").update({ role: target.role }).eq("id", targetId);
            return json(500, { error: "Role not changed, because the change could not be logged" });
      }

      return json(200, { ok: true, role: newRole });
});