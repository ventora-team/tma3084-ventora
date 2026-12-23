import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { CORS, callerId, json } from "../_shared/owner.ts";

// The first problem with a temporary password, or null if it is fine.
export function checkTemporaryPassword(password: string): string | null {
  if (password.length < 8) return "Password must be at least 8 characters";
  return null;
}

// Sets a temporary password for a staff or admin account. Owner only.
// The person must change it at next login, and their existing sessions end now.
export async function handler(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);

  const actor = await callerId(req);
  if (!actor) return json({ error: "Owner login required" }, 403);

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Owner only, checked from the stored role. Admins cannot reset passwords.
  const { data: caller } = await admin
    .from("profiles")
    .select("role, active")
    .eq("id", actor)
    .maybeSingle();
  if (!caller || caller.role !== "owner" || caller.active !== true) {
    return json({ error: "Only the owner can set a temporary password" }, 403);
  }

  const body = await req.json().catch(() => ({}));
  const userId = typeof body.user_id === "string" ? body.user_id : "";
  const password = typeof body.password === "string" ? body.password : "";
  if (!userId) return json({ error: "user_id is required" }, 400);
  if (userId === actor) {
    return json({ error: "The owner password is reset by the team, not here" }, 409);
  }
  const problem = checkTemporaryPassword(password);
  if (problem) return json({ error: problem }, 400);

  const { data: target } = await admin
    .from("profiles")
    .select("username, role")
    .eq("id", userId)
    .maybeSingle();
  if (!target) return json({ error: "Account not found" }, 404);
  if (target.role === "owner") {
    return json({ error: "The owner password is reset by the team, not here" }, 409);
  }

  // Order matters: the flag goes first, so a failure after this step still forces
  // a change at next login. The password is never stored or logged here.
  const flag = await admin
    .from("profiles")
    .update({ must_change_password: true })
    .eq("id", userId);
  if (flag.error) return json({ error: "Could not set the change-at-login flag" }, 500);

  const set = await admin.auth.admin.updateUserById(userId, { password });
  if (set.error) return json({ error: "Could not set the password" }, 500);

  const ended = await admin.rpc("revoke_user_sessions", { p_user_id: userId });
  if (ended.error) {
    return json({ error: "Password set, but sessions could not be ended. Try again." }, 500);
  }

  const log = await admin.from("activity_log").insert({
    actor_id: actor,
    event_type: "account",
    summary: `Temporary password set for ${target.username}`,
  });
  if (log.error) {
    return json({ error: "Password set, but the activity log could not be written" }, 500);
  }

  return json({ ok: true, username: target.username });
}

if (import.meta.main) Deno.serve(handler);
