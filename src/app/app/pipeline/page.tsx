"use client";
import { useMemo, useState } from "react";
import { Plus, Phone, Target } from "lucide-react";
import { PageHeader } from "@/components/frame/Frame";
import { useStore, fmtMoney } from "@/lib/store";
import { localDay, dayLabel } from "@/lib/dates";
import { isOpen, isLost, openTotal, salesStatusOf, SALES_STATUS_LABELS, bookedAmount } from "@/lib/sales";
import type { Project } from "@/lib/types";
import NewInquiryDialog from "@/components/crm/NewInquiryDialog";
import InquiryPanel from "@/components/crm/InquiryPanel";
import { LoadError } from "@/components/crm/ui";

type Filter = "attention" | "open" | "won" | "lost";
const FILTERS: { key: Filter; label: string }[] = [
  { key: "attention", label: "Needs attention" },
  { key: "open", label: "All open" },
  { key: "won", label: "Won" },
  { key: "lost", label: "Lost" },
];

export default function PipelinePage() {
  const { projects, clients, tasks, loading, loadError, reload, canWrite } = useStore();
  const [filter, setFilter] = useState<Filter>("attention");
  const [adding, setAdding] = useState(false);
  const [openId, setOpenId] = useState<string | null>(null);
  const today = localDay();

  // Earliest open callback date per inquiry.
  const nextCall = useMemo(() => {
    const m = new Map<string, string>();
    for (const t of tasks) {
      if (t.kind !== "callback" || !t.projectId || !t.dueDate || !(t.status === "open" || t.status === "in_progress")) continue;
      const cur = m.get(t.projectId);
      if (!cur || t.dueDate < cur) m.set(t.projectId, t.dueDate);
    }
    return m;
  }, [tasks]);

  const open = projects.filter(isOpen);
  // An open estimate needs attention when nobody is due to call, the call is overdue,
  // or the customer's decision date has passed.
  const needsAttention = (p: Project) => {
    const n = nextCall.get(p.id);
    return !n || n < today || (!!p.decisionDate && p.decisionDate < today);
  };

  const rows = (() => {
    switch (filter) {
      case "attention": return open.filter(needsAttention);
      case "open": return open;
      case "won": return projects.filter((p) => salesStatusOf(p) === "won" && !isLost(p))
        .sort((a, b) => (b.wonAt || "").localeCompare(a.wonAt || ""));
      case "lost": return projects.filter(isLost);
    }
  })();
  // Open work: no callback first, then the most overdue call.
  const sorted = filter === "attention" || filter === "open"
    ? [...rows].sort((a, b) => (nextCall.get(a.id) ?? "").localeCompare(nextCall.get(b.id) ?? ""))
    : rows;

  const totals = openTotal(projects);
  const attentionCount = open.filter(needsAttention).length;
  const clientOf = (id?: string) => clients.find((c) => c.id === id);

  if (loadError) return <><PageHeader title="Pipeline" /><LoadError message={loadError} onRetry={reload} /></>;

  return (
    <>
      <PageHeader
        title="Pipeline"
        sub={loading ? "Loading…" : [
          `${open.length} open`,
          totals.counted ? `${fmtMoney(totals.total)} priced` : "",
          totals.unknown ? `${totals.unknown} not priced yet` : "",
        ].filter(Boolean).join(" · ")}
        action={canWrite ? (
          <button onClick={() => setAdding(true)} className="btn btn-primary min-h-[44px]"><Plus className="w-4 h-4" /> Add inquiry</button>
        ) : null}
      />

      <div role="tablist" aria-label="Filter estimates" className="flex flex-wrap gap-2 mb-5">
        {FILTERS.map((f) => (
          <button
            key={f.key} role="tab" aria-selected={filter === f.key}
            onClick={() => setFilter(f.key)}
            className={`btn min-h-[44px] whitespace-nowrap ${filter === f.key ? "!border-amber-500 !text-amber-500" : ""}`}
          >
            {f.label}{f.key === "attention" ? ` · ${attentionCount}` : ""}
          </button>
        ))}
      </div>

      {!loading && sorted.length === 0 && (
        <div className="card p-10 text-center max-w-xl">
          <Target className="w-7 h-7 mx-auto mb-3 text-amber-500" />
          <p className="text-neutral-400 text-[14px]">
            {filter === "attention" ? "Every open estimate has a callback on the calendar." : "Nothing here yet."}
          </p>
        </div>
      )}

      <ul className="space-y-2 max-w-3xl">
        {sorted.map((p) => {
          const c = clientOf(p.clientId);
          const status = salesStatusOf(p);
          const n = nextCall.get(p.id);
          const amount = status === "won" ? bookedAmount(p) : p.contractTotal;
          return (
            <li key={p.id} className="card p-3 sm:p-4 flex items-center gap-3">
              <button className="flex-1 min-w-0 text-left min-h-[44px]" onClick={() => setOpenId(p.id)}>
                <div className="flex items-baseline justify-between gap-3">
                  <span className="text-[15px] font-semibold text-white truncate">{c?.name ?? "No contact"}</span>
                  <span className={`text-[14px] font-semibold shrink-0 ${amount == null ? "text-neutral-500" : "text-white"}`}>
                    {amount == null ? "Not priced" : fmtMoney(amount)}
                  </span>
                </div>
                <div className="text-[13px] text-neutral-400 truncate">
                  {p.name} · <span className={status === "won" ? "text-amber-500" : ""}>{SALES_STATUS_LABELS[status]}</span>
                  {p.leadSource ? ` · ${p.leadSource}` : ""}
                </div>
                {(filter === "attention" || filter === "open") && (
                  <div className={`text-[12px] mt-0.5 ${!n || n < today ? "text-red-400" : "text-neutral-500"}`}>
                    {n ? `Call: ${dayLabel(n, today)}` : "No callback scheduled"}
                    {p.decisionDate ? ` · deciding by ${dayLabel(p.decisionDate, today)}` : ""}
                  </div>
                )}
                {filter === "lost" && p.lostReason && <div className="text-[12px] text-neutral-500 truncate">{p.lostReason}</div>}
              </button>
              {c?.phone && (filter === "attention" || filter === "open") && (
                <a href={`tel:${c.phone}`} aria-label={`Call ${c.name}`} className="btn min-h-[44px] min-w-[44px] justify-center">
                  <Phone className="w-4 h-4" /><span className="hidden sm:inline">Call</span>
                </a>
              )}
            </li>
          );
        })}
      </ul>

      {adding && <NewInquiryDialog onClose={() => setAdding(false)} />}
      {openId && <InquiryPanel projectId={openId} onClose={() => setOpenId(null)} />}
    </>
  );
}
