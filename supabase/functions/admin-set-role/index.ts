import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { CORS, callerId, json } from "../_shared/owner.ts";

const ROLES = ["staff", "admin"];

// The first problem with a requested role, or null if it is allowed.
export function checkRole(role: unknown): string | null {
  if (typeof role !== "string" || !ROLES.includes(role)) {
    return "Role must be staff or admin";
  }
  return null;
}

// Changes a staff or admin account's role. Owner only. Logged to the activity log.
export async function handler(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const actor = await callerId(req);
  if (!actor) return json({ error: "Owner login required" }, 403);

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

  // Owner only. Checked by role itself, because is_owner() also covers admin.
  const { data: caller } = await admin
    .from("profiles")
    .select("username, role, active")
    .eq("id", actor)
    .maybeSingle();
  if (!caller || caller.role !== "owner" || caller.active !== true) {
    return json({ error: "Only the owner can change roles" }, 403);
  }

  let body: { user_id?: unknown; role?: unknown };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }
  const targetId = body.user_id;
  const newRole = body.role;
  if (typeof targetId !== "string" || targetId.length === 0) {
    return json({ error: "user_id is required" }, 400);
  }
  const roleProblem = checkRole(newRole);
  if (roleProblem) return json({ error: roleProblem }, 400);
  if (targetId === actor) {
    return json({ error: "You cannot change your own role" }, 409);
  }

  const { data: target } = await admin
    .from("profiles")
    .select("username, role")
    .eq("id", targetId)
    .maybeSingle();
  if (!target) return json({ error: "Account not found" }, 404);
  if (target.role === "owner") {
    return json({ error: "The owner role cannot be changed" }, 409);
  }
  if (target.role === newRole) {
    return json({ ok: true, role: newRole, unchanged: true }, 200);
  }

  // Change the role as the owner, so the trigger and RLS check the owner (auth.uid()).
  // A blocked update returns no error and no rows, so check that a row changed.
  const { data: updated, error: updErr } = await userClient
    .from("profiles")
    .update({ role: newRole })
    .eq("id", targetId)
    .select("id");
  if (updErr || !updated || updated.length === 0) {
    return json({ error: "Could not change role" }, 500);
  }

  const { error: logErr } = await admin.from("activity_log").insert({
    actor_id: actor,
    actor_username: caller.username,
    target_id: targetId,
    target_username: target.username,
    event_type: "account",
    summary: `Changed ${target.username} from ${target.role} to ${newRole}`,
  });
  if (logErr) {
    // Undo the change so the role and the log never disagree.
    await userClient.from("profiles").update({ role: target.role }).eq("id", targetId);
    return json({ error: "Role not changed, because the change could not be logged" }, 500);
  }

  return json({ ok: true, role: newRole }, 200);
}

if (import.meta.main) Deno.serve(handler);
