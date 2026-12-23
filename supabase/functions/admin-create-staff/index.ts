import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { CORS, callerId, isOwnerOrAdmin, json } from "../_shared/owner.ts";

const USERNAME = /^[a-z0-9_]{3,30}$/;

// The first problem with a new account, or null if it is fine.
export function checkNewAccount(username: string, password: string): string | null {
  if (!USERNAME.test(username)) return "Username: 3 to 30 letters, digits or underscores, no spaces";
  if (password.length < 8) return "Password must be at least 8 characters";
  return null;
}

// Creates a staff account with the password the owner sets. Owner or admin only.
export async function handler(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);
  if (!(await isOwnerOrAdmin(req))) return json({ error: "Owner login required" }, 403);

  const actor = await callerId(req);
  if (!actor) return json({ error: "Owner login required" }, 403);

  const body = await req.json().catch(() => ({}));
  const username = typeof body.username === "string" ? body.username.trim().toLowerCase() : "";
  const password = typeof body.password === "string" ? body.password : "";
  const fullName = typeof body.full_name === "string" ? body.full_name.trim().slice(0, 80) : "";

  const problem = checkNewAccount(username, password);
  if (problem) return json({ error: problem }, 400);

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data: taken } = await admin
    .from("profiles")
    .select("id")
    .eq("username", username)
    .maybeSingle();
  if (taken) return json({ error: "That username is already taken" }, 409);

  // The password goes straight to Supabase Auth. It is never stored in our tables or logged.
  const created = await admin.auth.admin.createUser({
    email: `${username}@mawarcake.example.com`,
    password,
    email_confirm: true,
    user_metadata: { username, full_name: fullName },
  });
  if (created.error || !created.data.user) {
    return json({ error: "Could not create the account" }, 400);
  }
  const newId = created.data.user.id;

  // The trigger makes new profiles inactive. The new account starts active and must
  // change its temporary password at first login (FR-11).
  const activate = await admin
    .from("profiles")
    .update({ active: true, must_change_password: true })
    .eq("id", newId);
  const log = activate.error
    ? activate
    : await admin.from("activity_log").insert({
        actor_id: actor,
        event_type: "account",
        summary: `Staff account ${username} created`,
      });

  if (log.error) {
    // Nothing half-made may be kept: remove the new account and report the failure.
    await admin.auth.admin.deleteUser(newId);
    return json({ error: "Could not finish creating the account, so nothing was kept" }, 500);
  }

  return json({ ok: true, id: newId, username }, 201);
}

if (import.meta.main) Deno.serve(handler);