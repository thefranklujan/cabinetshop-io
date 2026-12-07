"use client";
import { useMemo, useState } from "react";
import { Plus, Phone, CheckCircle2, PhoneCall } from "lucide-react";
import { PageHeader } from "@/components/frame/Frame";
import { useStore } from "@/lib/store";
import { localDay, dueBucket, dayLabel, type DueBucket } from "@/lib/dates";
import { isOpen } from "@/lib/sales";
import type { Task } from "@/lib/types";
import NewInquiryDialog from "@/components/crm/NewInquiryDialog";
import InquiryPanel from "@/components/crm/InquiryPanel";
import { LoadError } from "@/components/crm/ui";

const GROUPS: { key: Exclude<DueBucket, "undated">; title: string }[] = [
  { key: "overdue", title: "Overdue" },
  { key: "today", title: "Today" },
  { key: "upcoming", title: "Upcoming" },
];

export default function FollowupsPage() {
  const { tasks, projects, clients, loading, loadError, reload, canWrite, updateTask } = useStore();
  const [adding, setAdding] = useState(false);
  const [openId, setOpenId] = useState<string | null>(null);
  const [busyId, setBusyId] = useState<string | null>(null);
  const today = localDay();

  const isActive = (t: Task) => t.status === "open" || t.status === "in_progress";
  const callbacks = useMemo(
    () => tasks
      .filter((t) => t.kind === "callback" && isActive(t) && t.projectId)
      .sort((a, b) => (a.dueDate || "9999").localeCompare(b.dueDate || "9999")),
    [tasks],
  );

  // Open inquiries with no scheduled callback still need a decision.
  const needsNextStep = projects.filter(
    (p) => p.salesStatus != null && isOpen(p) &&
      !callbacks.some((t) => t.projectId === p.id && t.dueDate),
  );

  const projectOf = (id?: string) => projects.find((p) => p.id === id);
  const clientOf = (id?: string) => clients.find((c) => c.id === id);

  const complete = async (t: Task) => {
    setBusyId(t.id);
    await updateTask(t.id, { status: "done" });
    setBusyId(null);
  };

  if (loadError) return <><PageHeader title="Follow-ups" /><LoadError message={loadError} onRetry={reload} /></>;

  const counts = Object.fromEntries(GROUPS.map((g) => [g.key, callbacks.filter((t) => dueBucket(t.dueDate, today) === g.key).length]));

  return (
    <>
      <PageHeader
        title="Follow-ups"
        sub={loading ? "Loading…" : `${counts.overdue} overdue · ${counts.today} today · ${counts.upcoming} upcoming`}
        action={canWrite ? (
          <button onClick={() => setAdding(true)} className="btn btn-primary min-h-[44px]"><Plus className="w-4 h-4" /> Add inquiry</button>
        ) : null}
      />

      {!loading && callbacks.length === 0 && needsNextStep.length === 0 && (
        <div className="card p-10 text-center max-w-xl">
          <PhoneCall className="w-7 h-7 mx-auto mb-3 text-amber-500" />
          <h2 className="text-lg font-bold mb-1">Who do you owe a call?</h2>
          <p className="text-neutral-400 text-[14px] mb-5">
            Add the last person who asked about cabinets and pick a day to call them back.
            They’ll show up here on that day.
          </p>
          {canWrite && <button onClick={() => setAdding(true)} className="btn btn-primary min-h-[44px]"><Plus className="w-4 h-4" /> Add your first inquiry</button>}
        </div>
      )}

      <div className="space-y-7 max-w-3xl">
        {GROUPS.map((g) => {
          const rows = callbacks.filter((t) => dueBucket(t.dueDate, today) === g.key);
          if (rows.length === 0) return null;
          return (
            <section key={g.key} aria-labelledby={`h-${g.key}`}>
              <h2 id={`h-${g.key}`} className={`label ${g.key === "overdue" ? "!text-red-400" : ""}`}>
                {g.title} · {rows.length}
              </h2>
              <ul className="space-y-2">
                {rows.map((t) => {
                  const p = projectOf(t.projectId);
                  const c = clientOf(p?.clientId);
                  return (
                    <li key={t.id} className="card p-3 sm:p-4 flex items-center gap-3">
                      <button className="flex-1 min-w-0 text-left min-h-[44px]" onClick={() => p && setOpenId(p.id)}>
                        <div className="text-[15px] font-semibold text-white truncate">{c?.name ?? "No contact"}</div>
                        <div className="text-[13px] text-neutral-400 truncate">{p?.name} · {t.title}</div>
                        {p?.description && <div className="text-[12px] text-neutral-500 truncate">{p.description}</div>}
                        <div className={`text-[12px] mt-0.5 ${g.key === "overdue" ? "text-red-400" : "text-neutral-500"}`}>
                          {dayLabel(t.dueDate, today)}
                        </div>
                      </button>
                      {c?.phone && (
                        <a href={`tel:${c.phone}`} aria-label={`Call ${c.name}`} className="btn min-h-[44px] min-w-[44px] justify-center">
                          <Phone className="w-4 h-4" /><span className="hidden sm:inline">Call</span>
                        </a>
                      )}
                      {canWrite && (
                        <button
                          className="btn min-h-[44px] min-w-[44px] justify-center" disabled={busyId === t.id}
                          aria-label={`Mark callback to ${c?.name ?? "contact"} done`} onClick={() => complete(t)}
                        >
                          <CheckCircle2 className="w-4 h-4" /><span className="hidden sm:inline">Done</span>
                        </button>
                      )}
                    </li>
                  );
                })}
              </ul>
            </section>
          );
        })}

        {needsNextStep.length > 0 && (
          <section aria-labelledby="h-next">
            <h2 id="h-next" className="label">Needs a next step · {needsNextStep.length}</h2>
            <ul className="space-y-2">
              {needsNextStep.map((p) => (
                <li key={p.id}>
                  <button className="card p-3 sm:p-4 w-full text-left min-h-[44px] hover:border-amber-500/30" onClick={() => setOpenId(p.id)}>
                    <div className="text-[15px] font-semibold text-white truncate">{clientOf(p.clientId)?.name ?? "No contact"}</div>
                    <div className="text-[13px] text-neutral-400 truncate">{p.name} · pick a callback day</div>
                  </button>
                </li>
              ))}
            </ul>
          </section>
        )}
      </div>

      {adding && <NewInquiryDialog onClose={() => setAdding(false)} />}
      {openId && <InquiryPanel projectId={openId} onClose={() => setOpenId(null)} />}
    </>
  );
}
