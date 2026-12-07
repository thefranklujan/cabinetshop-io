"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";

const PLANS = ["free", "pro", "max", "starter", "shop", "scale"] as const;
const KINDS = [
  { value: "payment", label: "Payment received" },
  { value: "grant", label: "Grant (no payment)" },
  { value: "cancel", label: "Cancel" },
  { value: "correction", label: "Correction" },
] as const;

// Founder-only: record a payment or change a shop's plan. platform_set_plan() checks the
// founder, logs every change, and ignores a receipt reference it has already applied.
export default function PlanControl({ shopId, shopName, plan, paidThrough }: {
  shopId: string; shopName: string; plan: string; paidThrough: string | null;
}) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [f, setF] = useState({ kind: "payment", plan: plan === "free" ? "pro" : plan, paidThrough: paidThrough ?? "", reference: "", amount: "", note: "" });
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState("");
  const paid = f.plan === "pro" || f.plan === "max";

  const submit = async () => {
    setBusy(true);
    setMsg("");
    const { data, error } = await createClient().rpc("platform_set_plan", {
      p_workspace: shopId,
      p_kind: f.kind,
      p_plan: f.plan,
      p_paid_through: paid ? f.paidThrough || null : null,
      p_reference: f.reference.trim() || null,
      p_amount: f.amount.trim() === "" ? null : Number(f.amount.replace(/[$,\s]/g, "")),
      p_note: f.note.trim() || null,
    });
    setBusy(false);
    if (error) return setMsg(error.message);
    if ((data as { status?: string })?.status === "duplicate") return setMsg("That receipt was already applied. Nothing changed.");
    setOpen(false);
    router.refresh();
  };

  if (!open) return <button className="btn text-[12px]" onClick={() => setOpen(true)}>Change</button>;

  return (
    <div className="space-y-2 min-w-[240px]" aria-label={`Change plan for ${shopName}`}>
      <select aria-label="What happened" className="input" value={f.kind} onChange={(e) => setF({ ...f, kind: e.target.value })}>
        {KINDS.map((k) => <option key={k.value} value={k.value}>{k.label}</option>)}
      </select>
      <select aria-label="Plan" className="input" value={f.plan} onChange={(e) => setF({ ...f, plan: e.target.value })}>
        {PLANS.map((p) => <option key={p} value={p}>{p}</option>)}
      </select>
      {paid && (
        <label className="block text-[11px] text-neutral-500">Paid through
          <input type="date" className="input" value={f.paidThrough} onChange={(e) => setF({ ...f, paidThrough: e.target.value })} />
        </label>
      )}
      {f.kind === "payment" && (
        <>
          <input aria-label="Receipt reference" className="input" placeholder="Receipt or invoice number" value={f.reference} onChange={(e) => setF({ ...f, reference: e.target.value })} />
          <input aria-label="Amount" className="input" inputMode="decimal" placeholder="Amount $" value={f.amount} onChange={(e) => setF({ ...f, amount: e.target.value })} />
        </>
      )}
      <input aria-label="Note" className="input" placeholder="Note (optional)" value={f.note} onChange={(e) => setF({ ...f, note: e.target.value })} />
      {msg && <p role="status" className="text-[12px] text-red-400">{msg}</p>}
      <div className="flex gap-2">
        <button className="btn text-[12px]" onClick={() => setOpen(false)}>Cancel</button>
        <button
          className="btn btn-primary text-[12px]"
          disabled={busy || (paid && !f.paidThrough) || (f.kind === "payment" && (!f.reference.trim() || !f.amount.trim()))}
          onClick={submit}
        >
          {busy ? "Saving…" : "Save"}
        </button>
      </div>
    </div>
  );
}
