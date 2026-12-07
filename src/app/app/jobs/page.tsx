"use client";
import { useState } from "react";
import { Hammer, CheckCircle2, RotateCcw } from "lucide-react";
import { PageHeader } from "@/components/frame/Frame";
import { useStore, fmtMoney } from "@/lib/store";
import { bookedAmount, salesStatusOf, sumAmounts } from "@/lib/sales";
import InquiryPanel from "@/components/crm/InquiryPanel";
import { LoadError } from "@/components/crm/ui";

// Won work on Pro: a plain list from handoff to done. Production stages, gates and the
// board come with Max.
export default function JobsPage() {
  const { projects, clients, loading, loadError, reload, canWrite, updateProject } = useStore();
  const [openId, setOpenId] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);

  const won = projects.filter((p) => salesStatusOf(p) === "won");
  const active = won.filter((p) => p.stage !== "Complete").sort((a, b) => (a.wonAt || "").localeCompare(b.wonAt || ""));
  const done = won.filter((p) => p.stage === "Complete").sort((a, b) => (b.wonAt || "").localeCompare(a.wonAt || ""));
  const inProgress = sumAmounts(active.map(bookedAmount));
  const clientOf = (id?: string) => clients.find((c) => c.id === id);

  const setStage = async (id: string, stage: "Complete" | "Design") => {
    setBusyId(id);
    await updateProject(id, { stage });
    setBusyId(null);
  };

  if (loadError) return <><PageHeader title="Jobs" /><LoadError message={loadError} onRetry={reload} /></>;

  const list = (rows: typeof won, complete: boolean) => (
    <ul className="space-y-2">
      {rows.map((p) => {
        const amount = bookedAmount(p);
        return (
          <li key={p.id} className="card p-3 sm:p-4 flex items-center gap-3">
            <button className="flex-1 min-w-0 text-left min-h-[44px]" onClick={() => setOpenId(p.id)}>
              <div className="flex items-baseline justify-between gap-3">
                <span className="text-[15px] font-semibold text-white truncate">{clientOf(p.clientId)?.name ?? "No contact"}</span>
                <span className="text-[14px] font-semibold shrink-0 text-white">{amount == null ? "—" : fmtMoney(amount)}</span>
              </div>
              <div className="text-[13px] text-neutral-400 truncate">
                {p.name}{p.wonAt ? ` · won ${new Date(p.wonAt).toLocaleDateString()}` : ""}
              </div>
            </button>
            {canWrite && (
              <button
                className="btn min-h-[44px] min-w-[44px] justify-center" disabled={busyId === p.id}
                aria-label={complete ? `Reopen ${p.name}` : `Mark ${p.name} complete`}
                onClick={() => setStage(p.id, complete ? "Design" : "Complete")}
              >
                {complete ? <RotateCcw className="w-4 h-4" /> : <CheckCircle2 className="w-4 h-4" />}
                <span className="hidden sm:inline">{complete ? "Reopen" : "Complete"}</span>
              </button>
            )}
          </li>
        );
      })}
    </ul>
  );

  return (
    <>
      <PageHeader
        title="Jobs"
        sub={loading ? "Loading…" : [
          `${active.length} in progress`,
          inProgress.counted ? `${fmtMoney(inProgress.total)} booked` : "",
          inProgress.unknown ? `${inProgress.unknown} without an amount` : "",
        ].filter(Boolean).join(" · ")}
      />
      {!loading && won.length === 0 && (
        <div className="card p-10 text-center max-w-xl">
          <Hammer className="w-7 h-7 mx-auto mb-3 text-amber-500" />
          <p className="text-neutral-400 text-[14px]">When you mark an estimate won, the job shows up here.</p>
        </div>
      )}
      <div className="space-y-7 max-w-3xl">
        {active.length > 0 && <section><h2 className="label">In progress · {active.length}</h2>{list(active, false)}</section>}
        {done.length > 0 && <section><h2 className="label">Complete · {done.length}</h2>{list(done, true)}</section>}
      </div>
      {openId && <InquiryPanel projectId={openId} onClose={() => setOpenId(null)} />}
    </>
  );
}
