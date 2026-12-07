"use client";
import { PageHeader } from "@/components/frame/Frame";
import { useStore } from "@/lib/store";
import { createClient } from "@/lib/supabase/client";
import { Plus, Trash2, Mail, Shield, UserCheck } from "lucide-react";
import { useEffect, useState } from "react";

type Member = { user_id: string; role: string; joined_at: string; email?: string };
type Invite = { id: string; email: string; role: string; created_at: string };

export default function TeamPage() {
  const { workspaceId, canManage } = useStore();
  const supabase = createClient();
  const [members, setMembers] = useState<Member[]>([]);
  const [invites, setInvites] = useState<Invite[]>([]);
  const [open, setOpen] = useState(false);
  const [email, setEmail] = useState("");
  const [role, setRole] = useState<"admin" | "member" | "viewer">("member");
  const [err, setErr] = useState("");
  const [loading, setLoading] = useState(false);

  const reload = async () => {
    if (!workspaceId) return;
    // workspace_member_emails is a SECURITY DEFINER RPC that joins auth.users,
    // guarded by the caller's own workspace membership.
    const { data: m, error: mErr } = await supabase.rpc("workspace_member_emails", { ws: workspaceId });
    if (mErr) setErr(`Could not load members: ${mErr.message}`);
    setMembers((m || []) as any);

    const { data: i, error: iErr } = await supabase
      .from("workspace_invites")
      .select("id, email, role, created_at")
      .eq("workspace_id", workspaceId)
      .order("created_at", { ascending: false });
    // Surface a failed invite read — a permission bug here once rendered as a
    // permanently empty "No pending invites" list.
    if (iErr) setErr(`Could not load pending invites: ${iErr.message}`);
    setInvites((i || []) as any);
  };

  useEffect(() => {
    reload();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [workspaceId]);

  const sendInvite = async () => {
    if (!email || !workspaceId) return;
    setLoading(true);
    setErr("");
    const { error } = await supabase.from("workspace_invites").insert({
      workspace_id: workspaceId,
      email: email.toLowerCase().trim(),
      role,
    });
    setLoading(false);
    if (error) {
      // RLS refuses invites on Free (one person) and on a lapsed paid plan.
      return setErr(error.code === "42501" || /row-level security/i.test(error.message)
        ? "Your plan doesn't include teammates. Adding a team comes with Pro."
        : error.message);
    }
    setEmail("");
    setOpen(false);
    reload();
  };

  const revoke = async (id: string) => {
    await supabase.from("workspace_invites").delete().eq("id", id);
    reload();
  };

  // Owner/admin only. RLS (wm_update) protects the owner row and forbids minting a new
  // owner; this just surfaces the allowed admin/member/viewer transitions.
  const updateRole = async (userId: string, newRole: string) => {
    if (!workspaceId) return;
    setErr("");
    const { error } = await supabase
      .from("workspace_members")
      .update({ role: newRole })
      .eq("workspace_id", workspaceId)
      .eq("user_id", userId);
    if (error) return setErr(error.message);
    reload();
  };

  return (
    <>
      <PageHeader
        title="Team"
        sub={`${members.length} members · ${invites.length} pending invites`}
        action={
          canManage ? (
            <button onClick={() => setOpen(true)} className="btn btn-primary">
              <Plus className="w-4 h-4" /> Invite Member
            </button>
          ) : null
        }
      />

      {!canManage && (
        <div className="card p-4 mb-6 text-[13px] text-neutral-400 border-amber-500/20">
          You have read-only access to the team. Only owners and admins can invite or remove members.
        </div>
      )}

      {err && !open && (
        <div className="card p-4 mb-6 text-[13px] text-red-400 border-red-500/20">{err}</div>
      )}

      <div className="grid lg:grid-cols-2 gap-6">
        <div className="card p-6">
          <h2 className="text-[15px] font-bold mb-5 flex items-center gap-2">
            <UserCheck className="w-4 h-4 text-amber-500" /> Active Members
          </h2>
          <div className="space-y-3">
            {members.map((m) => (
              <div key={m.user_id} className="flex items-center justify-between py-3 border-b border-neutral-900 last:border-0">
                <div className="flex items-center gap-3">
                  <div className="w-9 h-9 rounded-full bg-amber-500/15 border border-amber-500/30 grid place-items-center text-amber-500 text-xs font-bold">
                    {(m.email || m.user_id).slice(0, 2).toUpperCase()}
                  </div>
                  <div>
                    <div className="text-[13px] font-semibold text-white">{m.email || `${m.user_id.slice(0, 8)}…`}</div>
                    <div className="text-[11px] text-neutral-500">Joined {m.joined_at?.slice(0, 10)}</div>
                  </div>
                </div>
                {canManage && m.role !== "owner" ? (
                  <select
                    value={m.role}
                    onChange={(e) => updateRole(m.user_id, e.target.value)}
                    className="bg-[#0f0f0f] border border-line rounded-lg px-2.5 py-1.5 text-[12px] text-white outline-none focus:border-amber-500"
                  >
                    <option value="admin">Admin</option>
                    <option value="member">Member</option>
                    <option value="viewer">Viewer</option>
                  </select>
                ) : (
                  <span className="chip chip-accent flex items-center gap-1">
                    <Shield className="w-3 h-3" /> {m.role}
                  </span>
                )}
              </div>
            ))}
          </div>
        </div>

        <div className="card p-6">
          <h2 className="text-[15px] font-bold mb-5 flex items-center gap-2">
            <Mail className="w-4 h-4 text-amber-500" /> Pending Invites
          </h2>
          {invites.length === 0 ? (
            <div className="text-[13px] text-neutral-600">No pending invites.</div>
          ) : (
            <div className="space-y-3">
              {invites.map((i) => (
                <div key={i.id} className="flex items-center justify-between py-3 border-b border-neutral-900 last:border-0">
                  <div>
                    <div className="text-[13px] font-semibold text-white">{i.email}</div>
                    <div className="text-[11px] text-neutral-500">
                      Invited as {i.role} · {i.created_at?.slice(0, 10)}
                    </div>
                  </div>
                  {canManage && (
                    <button onClick={() => revoke(i.id)} className="text-neutral-700 hover:text-red-400">
                      <Trash2 className="w-4 h-4" />
                    </button>
                  )}
                </div>
              ))}
            </div>
          )}
          <p className="text-[11px] text-neutral-600 mt-5 border-t border-neutral-900 pt-4">
            When someone signs up at CabinetShop.io with an invited email, or signs in if they already have an account, they're added to your shop.
          </p>
        </div>
      </div>

      {open && (
        <div className="fixed inset-0 bg-black/70 z-50 flex items-center justify-center p-4" onClick={() => setOpen(false)}>
          <div className="card max-w-md w-full p-7" onClick={(e) => e.stopPropagation()}>
            <h2 className="text-xl font-bold mb-5">Invite Team Member</h2>
            <div className="space-y-4">
              <div>
                <div className="label">Email</div>
                <input className="input" value={email} onChange={(e) => setEmail(e.target.value)} placeholder="crew@example.com" />
              </div>
              <div>
                <div className="label">Role</div>
                <select className="input" value={role} onChange={(e) => setRole(e.target.value as any)}>
                  <option value="admin">Admin (manage shop, can invite)</option>
                  <option value="member">Member (full access, no team)</option>
                  <option value="viewer">Viewer (read only)</option>
                </select>
              </div>
              {err && <div className="text-red-400 text-[12px]">{err}</div>}
            </div>
            <div className="flex gap-2 justify-end mt-6">
              <button className="btn" onClick={() => setOpen(false)}>Cancel</button>
              <button className="btn btn-primary" onClick={sendInvite} disabled={loading}>
                {loading ? "Sending…" : "Send Invite"}
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
