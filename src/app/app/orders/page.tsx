"use client";
import { PageHeader } from "@/components/frame/Frame";
import { useStore, fmtMoney } from "@/lib/store";
import { Plus, Trash2 } from "lucide-react";
import { useState } from "react";

const STATUS_COLORS: Record<string, string> = {
  Draft: "text-body",
  Sent: "text-info",
  Confirmed: "text-accent-deep",
  Received: "text-ok",
  Closed: "text-muted",
};

export default function OrdersPage() {
  const { pos, projects, addPO, updatePO, deletePO, canWrite, canManage } = useStore();
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({
    poNumber: "", supplier: "", projectId: "", status: "Draft" as any,
    total: 0, items: [], expectedDate: "",
  });

  return (
    <>
      <PageHeader
        title="Purchase Orders"
        sub={`${pos.length} POs · ${fmtMoney(pos.reduce((s, p) => s + p.total, 0))} total committed`}
        action={canWrite ? <button className="btn btn-primary" onClick={() => setOpen(true)}><Plus className="w-4 h-4" /> New PO</button> : null}
      />

      <div className="card overflow-x-auto">
        <table>
          <thead>
            <tr><th>PO #</th><th>Supplier</th><th>Job</th><th>Status</th><th>Total</th><th>Expected</th><th>Created</th><th></th></tr>
          </thead>
          <tbody>
            {pos.length === 0 && (
              <tr>
                <td colSpan={8} className="text-center py-12 text-muted text-[13px]">
                  No purchase orders yet. Track material orders per supplier and job
                  {canWrite ? " with New PO above." : "."}
                </td>
              </tr>
            )}
            {pos.map((p) => {
              const proj = projects.find((x) => x.id === p.projectId);
              return (
                <tr key={p.id}>
                  <td className="font-mono text-[12px] text-accent-deep">{p.poNumber}</td>
                  <td className="font-semibold text-ink">{p.supplier}</td>
                  <td>{proj?.name || "—"}</td>
                  <td>
                    <select
                      value={p.status}
                      disabled={!canWrite}
                      onChange={(e) => updatePO(p.id, { status: e.target.value as any })}
                      className={`bg-transparent border border-line rounded px-2 py-1 text-[12px] font-semibold disabled:opacity-60 ${STATUS_COLORS[p.status]}`}
                    >
                      <option>Draft</option><option>Sent</option><option>Confirmed</option><option>Received</option><option>Closed</option>
                    </select>
                  </td>
                  <td className="font-bold text-ink">{fmtMoney(p.total)}</td>
                  <td>{p.expectedDate}</td>
                  <td className="text-muted">{p.createdAt}</td>
                  <td>
                    {canManage && (
                      <button className="text-muted hover:text-danger" onClick={() => { if (confirm("Delete?")) deletePO(p.id); }}>
                        <Trash2 className="w-4 h-4" />
                      </button>
                    )}
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      {open && (
        <div className="fixed inset-0 bg-ink/40 z-50 flex items-center justify-center p-4" onClick={() => setOpen(false)}>
          <div className="card max-w-lg w-full p-7" onClick={(e) => e.stopPropagation()}>
            <h2 className="text-xl font-bold mb-5">New Purchase Order</h2>
            <div className="space-y-3">
              <div><div className="label">PO Number</div><input className="input" value={form.poNumber} onChange={(e) => setForm({ ...form, poNumber: e.target.value })} /></div>
              <div><div className="label">Supplier</div><input className="input" value={form.supplier} onChange={(e) => setForm({ ...form, supplier: e.target.value })} /></div>
              <div><div className="label">Project (optional)</div>
                <select className="input" value={form.projectId} onChange={(e) => setForm({ ...form, projectId: e.target.value })}>
                  <option value="">— Stock —</option>
                  {projects.map((p) => <option key={p.id} value={p.id}>{p.jobNumber ? `${p.jobNumber} · ` : ""}{p.name}</option>)}
                </select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div><div className="label">Total</div><input type="number" className="input" value={form.total} onChange={(e) => setForm({ ...form, total: +e.target.value })} /></div>
                <div><div className="label">Expected Date</div><input type="date" className="input" value={form.expectedDate} onChange={(e) => setForm({ ...form, expectedDate: e.target.value })} /></div>
              </div>
            </div>
            <div className="flex gap-2 justify-end mt-6">
              <button className="btn" onClick={() => setOpen(false)}>Cancel</button>
              <button className="btn btn-primary" onClick={() => { if (form.supplier) { addPO(form); setOpen(false); setForm({ poNumber: "", supplier: "", projectId: "", status: "Draft", total: 0, items: [], expectedDate: "" }); } }}>Create PO</button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
