import { createClient } from "@/lib/supabase/server";
import PlanControl from "./PlanControl";
import { effectivePlan, utcToday } from "@/lib/plans";

export const dynamic = "force-dynamic";

const fmtMoney = (n: number) =>
  Number(n || 0).toLocaleString("en-US", { style: "currency", currency: "USD", maximumFractionDigits: 0 });

export default async function ShopsPage() {
  const supabase = createClient();

  // platform_shops() refuses anyone but the founder; shop rows are otherwise members-only.
  const { data: rows, error } = await supabase.rpc("platform_shops");
  const shopDetails = ((rows ?? []) as {
    id: string; name: string; slug: string; plan: string; paid_through: string | null; created_at: string;
    member_count: number; project_count: number; client_count: number;
  }[]).map((w) => ({ ...w, memberCount: Number(w.member_count), projectCount: Number(w.project_count), clientCount: Number(w.client_count) }));
  const shops = shopDetails;
  const today = utcToday();
  const { data: changes } = await supabase
    .from("plan_changes")
    .select("id, workspace_id, kind, from_plan, to_plan, to_paid_through, amount, reference, note, actor_email, created_at")
    .order("created_at", { ascending: false })
    .limit(30);
  const shopName = (id: string) => shops.find((w) => w.id === id)?.name ?? "Deleted shop";

  return (
    <>
      <div className="flex items-end justify-between flex-wrap gap-4" style={{ marginBottom: "28px" }}>
        <div>
          <h1 className="text-[28px] font-extrabold tracking-tight">All Shops</h1>
          <p className="text-neutral-500 text-[14px]" style={{ marginTop: "4px" }}>
            {error ? `Could not load shops: ${error.message}` : `${shops.length} shops on the platform`}
          </p>
        </div>
      </div>

      <div className="card overflow-x-auto">
        <table>
          <thead>
            <tr>
              <th>Shop Name</th>
              <th>Slug</th>
              <th>Plan</th>
              <th>Paid through</th>
              <th>Members</th>
              <th>Projects</th>
              <th>Clients</th>
              <th>Created</th>
              <th>Access</th>
            </tr>
          </thead>
          <tbody>
            {shopDetails.map((w) => (
              <tr key={w.id}>
                <td className="font-semibold text-white">{w.name}</td>
                <td className="font-mono text-[12px] text-neutral-500">{w.slug}</td>
                <td>
                  <span className={`chip ${w.plan === "pro" || w.plan === "max" ? "chip-accent" : ""}`}>{w.plan}</span>
                  {(w.plan === "pro" || w.plan === "max") && effectivePlan(w.plan, w.paid_through, today) === "free" && (
                    <span className="block text-[11px] text-red-400 mt-1">lapsed, acting as Free</span>
                  )}
                </td>
                <td className="text-[12px] text-neutral-400">{w.paid_through ?? "—"}</td>
                <td className="font-bold text-white">{w.memberCount}</td>
                <td>
                  <span className="text-amber-500 font-bold">{w.projectCount}</span>
                </td>
                <td>{w.clientCount}</td>
                <td className="text-[12px] text-neutral-500">{w.created_at?.slice(0, 10)}</td>
                <td><PlanControl shopId={w.id} shopName={w.name} plan={w.plan} paidThrough={w.paid_through} /></td>
              </tr>
            ))}
            {shops.length === 0 && (
              <tr>
                <td colSpan={9} className="text-center text-neutral-600" style={{ padding: "40px 16px" }}>
                  No shops yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      <h2 className="text-lg font-bold mt-10 mb-3">Plan changes</h2>
      <p className="text-neutral-500 text-[13px] mb-3">Every payment and access change, newest first. A grant is not proof of cash.</p>
      <div className="card overflow-x-auto">
        <table>
          <thead>
            <tr><th>When</th><th>Shop</th><th>What</th><th>Plan</th><th>Paid through</th><th>Amount</th><th>Receipt</th><th>By</th></tr>
          </thead>
          <tbody>
            {(changes ?? []).map((c) => (
              <tr key={c.id}>
                <td className="text-[12px] text-neutral-500">{c.created_at?.slice(0, 10)}</td>
                <td className="text-white">{shopName(c.workspace_id)}</td>
                <td>{c.kind}{c.note ? <span className="block text-[11px] text-neutral-500">{c.note}</span> : null}</td>
                <td className="text-[12px]">{c.from_plan} → {c.to_plan}</td>
                <td className="text-[12px]">{c.to_paid_through ?? "—"}</td>
                <td>{c.amount == null ? "—" : fmtMoney(Number(c.amount))}</td>
                <td className="font-mono text-[12px]">{c.reference ?? "—"}</td>
                <td className="text-[12px] text-neutral-500">{c.actor_email ?? "—"}</td>
              </tr>
            ))}
            {(changes ?? []).length === 0 && (
              <tr><td colSpan={8} className="text-center text-neutral-600" style={{ padding: "24px 16px" }}>No plan changes yet.</td></tr>
            )}
          </tbody>
        </table>
      </div>
    </>
  );
}
