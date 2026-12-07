import { cookies } from "next/headers";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { WorkspaceRole, Plan } from "./store";

export const ACTIVE_WORKSPACE_COOKIE = "cs_workspace";

type Membership = {
  role: WorkspaceRole;
  joined_at: string;
  workspace_id: string;
  workspaces: { id: string; name: string; plan: string | null } | null;
};

export type ActiveWorkspace = {
  id: string;
  name: string;
  role: WorkspaceRole;
  plan: Plan;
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
    .select("role, joined_at, workspace_id, workspaces ( id, name, plan )")
    .eq("user_id", userId)
    .order("joined_at", { ascending: true })
    .order("workspace_id", { ascending: true });

  const valid = ((data ?? []) as unknown as Membership[]).filter((m) => m.workspaces);
  if (valid.length === 0) return null;

  const preferred = cookies().get(ACTIVE_WORKSPACE_COOKIE)?.value;
  const active = valid.find((m) => m.workspaces!.id === preferred) ?? valid[0];
  return {
    id: active.workspaces!.id,
    name: active.workspaces!.name,
    role: active.role,
    // Only shops created on the Free plan get the callback CRM. Every existing shop
    // (starter/shop/scale labels) is a pilot and keeps every module.
    plan: active.workspaces!.plan === "free" ? "free" : "full",
    all: valid.map((m) => ({ id: m.workspaces!.id, name: m.workspaces!.name })),
  };
}
