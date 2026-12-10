import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { CORS, callerId, isOwnerOrAdmin, json } from "../_shared/owner.ts";

// The owner's own account can never be deactivated, so the shop is never locked out.
export function blockedReason(role: string, active: boolean): string | null {
  return role === "owner" && !active ? "The owner account cannot be deactivated" : null;
}

// Only a deactivation needs its sessions ended. Reactivation does not.
export function needsRevoke(active: boolean): boolean {
  return !active;
}

// Deactivates or reactivates a staff account. Owner or admin only.
export async function handler(req: Request): Promise<Response> {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);
  if (!(await isOwnerOrAdmin(req))) return json({ error: "Owner login required" }, 403);

  const actor = await callerId(req);
  if (!actor) return json({ error: "Owner login required" }, 403);

  const body = await req.json().catch(() => ({}));
  const userId = typeof body.user_id === "string" ? body.user_id : "";
  const active = body.active === true;
  if (!userId) return json({ error: "user_id is required" }, 400);

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const { data: target, error: readErr } = await admin
    .from("profiles")
    .select("username, role")
    .eq("id", userId)
    .single();
  if (readErr || !target) return json({ error: "Account not found" }, 404);

  // Name of the person making the change, copied into the log for display.
  const { data: actorRow } = await admin
    .from("profiles")
    .select("username")
    .eq("id", actor)
    .maybeSingle();

  const blocked = blockedReason(target.role, active);
  if (blocked) return json({ error: blocked }, 409);

  const change = await admin.from("profiles").update({ active }).eq("id", userId);
  if (change.error) return json({ error: "Could not update the account" }, 500);

  // Written with the service key, so the log stays append-only for everyone else (NFR-11).
  const log = await admin.from("activity_log").insert({
    actor_id: actor,
    actor_username: actorRow?.username ?? "unknown",
    target_id: userId,
    target_username: target.username,
    event_type: "account",
    summary: `Account ${target.username} ${active ? "reactivated" : "deactivated"}`,
  });
  if (log.error) {
    // No change without a log entry: put the account back as it was.
    await admin.from("profiles").update({ active: !active }).eq("id", userId);
    return json({ error: "Could not record the change, so nothing was changed" }, 500);
  }

  // Last step: the change is recorded, so now end any open sessions for a deactivated account.
  if (needsRevoke(active)) {
    const revoked = await admin.auth.admin.signOut(userId, "global");
    if (revoked.error) {
      // Deactivated and logged, but a session may still be open: say so, so it can be retried.
      return json({ error: "Deactivated, but open sessions could not be ended. Try again." }, 500);
    }
  }

  return json({ ok: true, username: target.username, active });
}

if (import.meta.main) Deno.serve(handler);