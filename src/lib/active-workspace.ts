import { cookies } from "next/headers";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { WorkspaceRole } from "./store";
import { effectivePlan, utcToday, type Plan } from "./plans";

export const ACTIVE_WORKSPACE_COOKIE = "cs_workspace";

type Membership = {
  role: WorkspaceRole;
  joined_at: string;
  workspace_id: string;
  workspaces: { id: string; name: string; plan: string | null; paid_through: string | null } | null;
};

export type ActiveWorkspace = {
  id: string;
  name: string;
  role: WorkspaceRole;
  plan: Plan;
  paidThrough: string | null;
  all: { id: string; name: string }[];
};

/**
 * The signed-in user's selected shop. Resolved through the caller's own membership rows
 * (explicitly filtered by user_id — wm_select RLS also returns co-members), ordered by join
 * time then workspace id so the default is deterministic. The cs_workspace cookie is honored
 * only when it names a shop the user belongs to, so a tampered cookie cannot escalate.
 */
export async function resolveActiveWorkspace(
  supabase: SupabaseClient,
  userId: string,
): Promise<ActiveWorkspace | null> {
  const { data } = await supabase
    .from("workspace_members")
    .select("role, joined_at, workspace_id, workspaces ( id, name, plan, paid_through )")
    .eq("user_id", userId)
    .order("joined_at", { ascending: true })
    .order("workspace_id", { ascending: true });

  const valid = ((data ?? []) as unknown as Membership[]).filter((m) => m.workspaces);
  if (valid.length === 0) return null;

  const preferred = cookies().get(ACTIVE_WORKSPACE_COOKIE)?.value;
  const active = valid.find((m) => m.workspaces!.id === preferred) ?? valid[0];
  const w = active.workspaces!;
  return {
    id: w.id,
    name: w.name,
    role: active.role,
    // Free and lapsed paid shops get the callback CRM; Pro its own screens. Existing
    // pilots (starter/shop/scale) keep every module. Same rule as plan_tier() in the database.
    plan: effectivePlan(w.plan, w.paid_through, utcToday()),
    paidThrough: w.paid_through,
    all: valid.map((m) => ({ id: m.workspaces!.id, name: m.workspaces!.name })),
  };
}
