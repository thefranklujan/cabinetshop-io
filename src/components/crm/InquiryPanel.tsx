"use client";
import { useState } from "react";
import { Phone, CheckCircle2, Trophy, XCircle, RotateCcw } from "lucide-react";
import { useStore, fmtMoney } from "@/lib/store";
import { localDay, dayLabel } from "@/lib/dates";
import { SALES_STATUS_LABELS, salesStatusOf } from "@/lib/sales";
import type { SalesStatus } from "@/lib/types";
import { Sheet, Field, TOUCH_INPUT } from "./ui";

const OPEN_STATUSES: SalesStatus[] = ["new", "contacted", "estimate_sent"];

export default function InquiryPanel({ projectId, onClose }: { projectId: string; onClose: () => void }) {
  const { projects, clients, tasks, plan, canWrite, updateProject, addTask, updateTask, markWon } = useStore();
  const p = projects.find((x) => x.id === projectId);
  const client = clients.find((c) => c.id === p?.clientId);
  const today = localDay();

  const [draft, setDraft] = useState(() => ({
    name: p?.name ?? "",
    description: p?.description ?? "",
    amount: p?.contractTotal == null ? "" : String(p.contractTotal),
  }));
  const [nextDate, setNextDate] = useState(localDay(1));
  const [nextTitle, setNextTitle] = useState("");
  const [mode, setMode] = useState<"none" | "won" | "lost">("none");
  const [wonAmount, setWonAmount] = useState(p?.contractTotal == null ? "" : String(p.contractTotal));
  const [lostReason, setLostReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState("");

  if (!p) return null;
  const status = salesStatusOf(p);
  const showMoney = plan !== "free";
  const callbacks = tasks.filter((t) => t.projectId === p.id && t.kind === "callback");
  const open = callbacks.filter((t) => t.status === "open" || t.status === "in_progress")
    .sort((a, b) => (a.dueDate || "9999").localeCompare(b.dueDate || "9999"));
  const done = callbacks.filter((t) => t.status === "done")
    .sort((a, b) => (b.doneAt || "").localeCompare(a.doneAt || ""));

  const run = async (fn: () => Promise<boolean>, ok: string) => {
    setBusy(true);
    setNote("");
    const success = await fn();
    setBusy(false);
    setNote(success ? ok : "That didn’t save. Try again.");
    return success;
  };

  const parseAmount = (s: string) => {
    const n = Number(s.replace(/[$,\s]/g, ""));
    return s.trim() === "" || Number.isNaN(n) ? null : n;
  };

  const saveDetails = () =>
    run(() => updateProject(p.id, {
      name: draft.name.trim() || p.name,
      description: draft.description,
      ...(showMoney ? { contractTotal: parseAmount(draft.amount) } : {}),
    }), "Saved.");

  const addCallback = async () => {
    if (await run(() => addTask({
      projectId: p.id, title: nextTitle.trim() || "Call back", dueDate: nextDate,
      status: "open", priority: "Normal", isBlocker: false, kind: "callback",
    }), "Callback scheduled.")) setNextTitle("");
  };

  return (
    <Sheet title={p.name} onClose={onClose}>
      <div className="flex items-center justify-between gap-3 mb-5 -mt-2">
        <div className="min-w-0">
          <div className="text-white font-semibold truncate">{client?.name ?? "No contact"}</div>
          <span className={`chip mt-1 ${status === "won" ? "chip-accent" : ""}`}>{SALES_STATUS_LABELS[status]}</span>
          {p.wonAt && (
            <span className="text-[12px] text-neutral-500 ml-2">
              Won {new Date(p.wonAt).toLocaleDateString()}{showMoney && p.wonAmount != null ? ` · agreed ${fmtMoney(p.wonAmount)}` : ""}
            </span>
          )}
        </div>
        {client?.phone && (
          <a href={`tel:${client.phone}`} className="btn btn-primary min-h-[44px] shrink-0"><Phone className="w-4 h-4" /> Call</a>
        )}
      </div>

      <section className="mb-6">
        <h3 className="label">Next callbacks</h3>
        {open.length === 0 && <p className="text-[13px] text-neutral-500 mb-2">No callback scheduled.</p>}
        <ul className="space-y-2 mb-3">
          {open.map((t) => (
            <li key={t.id} className="flex flex-wrap items-center gap-2 bg-[#0f0f0f] border border-line rounded-lg p-2">
              <div className="basis-full sm:basis-0 sm:flex-1 min-w-0 pl-1">
                <div className="text-[14px] text-white truncate">{t.title}</div>
                <div className={`text-[12px] ${t.dueDate && t.dueDate < today ? "text-red-400" : "text-neutral-500"}`}>
                  {t.dueDate ? dayLabel(t.dueDate, today) : "No date"}
                </div>
              </div>
              {canWrite && (
                <>
                  <input
                    type="date" aria-label={`Reschedule ${t.title}`} className="input flex-1 sm:flex-none sm:w-[150px] text-[16px] sm:text-[13px] min-h-[44px]"
                    key={t.dueDate} defaultValue={t.dueDate}
                    // Save when the picker closes, not on every keystroke of a typed date.
                    onBlur={(e) => e.target.value && e.target.value !== t.dueDate && run(() => updateTask(t.id, { dueDate: e.target.value }), "Rescheduled.")}
                  />
                  <button className="btn min-h-[44px]" disabled={busy} onClick={() => run(() => updateTask(t.id, { status: "done" }), "Marked done.")}>
                    <CheckCircle2 className="w-4 h-4" /> Done
                  </button>
                </>
              )}
            </li>
          ))}
        </ul>
        {canWrite && (
          <div className="flex gap-2 flex-wrap">
            <input type="date" aria-label="Next callback date" className="input w-full sm:w-[160px] text-[16px] sm:text-[13px] min-h-[44px]" value={nextDate} onChange={(e) => setNextDate(e.target.value)} />
            <input aria-label="Next step" className="input flex-1 min-w-[140px] text-[16px] sm:text-[13px] min-h-[44px]" placeholder="Call back" value={nextTitle} onChange={(e) => setNextTitle(e.target.value)} />
            <button className="btn min-h-[44px]" disabled={busy || !nextDate} onClick={addCallback}>Schedule</button>
          </div>
        )}
      </section>

      <section className="mb-6 space-y-3">
        <h3 className="label">Details</h3>
        <Field label="What they want">
          <input className={TOUCH_INPUT} value={draft.name} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
        </Field>
        <Field label="Notes">
          <textarea className={TOUCH_INPUT} rows={3} value={draft.description} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, description: e.target.value })} />
        </Field>
        {showMoney && (
          <Field label="Estimate amount (leave blank if not priced)">
            <input className={TOUCH_INPUT} inputMode="decimal" value={draft.amount} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, amount: e.target.value })} placeholder="$" />
          </Field>
        )}
        {canWrite && OPEN_STATUSES.includes(status) && (
          <Field label="Status">
            <select
              className={TOUCH_INPUT} value={status}
              onChange={(e) => run(() => updateProject(p.id, {
                salesStatus: e.target.value as SalesStatus,
                ...(e.target.value === "estimate_sent" && !p.estimateSentAt ? { estimateSentAt: today } : {}),
              }), "Status updated.")}
            >
              {OPEN_STATUSES.map((s) => <option key={s} value={s}>{SALES_STATUS_LABELS[s]}</option>)}
            </select>
          </Field>
        )}
        {canWrite && <button className="btn min-h-[44px]" disabled={busy} onClick={saveDetails}>Save details</button>}
      </section>

      {canWrite && OPEN_STATUSES.includes(status) && mode === "none" && (
        <div className="flex gap-2 flex-wrap border-t border-line pt-5">
          <button className="btn btn-primary min-h-[44px]" onClick={() => setMode("won")}><Trophy className="w-4 h-4" /> Mark won</button>
          <button className="btn min-h-[44px]" onClick={() => setMode("lost")}><XCircle className="w-4 h-4" /> Mark lost</button>
        </div>
      )}
      {mode === "won" && (
        <div className="border-t border-line pt-5 space-y-3">
          {showMoney && (
            <Field label="Agreed amount">
              <input className={TOUCH_INPUT} inputMode="decimal" value={wonAmount} onChange={(e) => setWonAmount(e.target.value)} placeholder="$" />
            </Field>
          )}
          <div className="flex gap-2">
            <button className="btn min-h-[44px]" onClick={() => setMode("none")}>Cancel</button>
            <button
              className="btn btn-primary min-h-[44px]" disabled={busy}
              onClick={async () => {
                if (await run(() => markWon(p.id, showMoney ? parseAmount(wonAmount) : null), "Marked won.")) setMode("none");
              }}
            >
              <Trophy className="w-4 h-4" /> Confirm win
            </button>
          </div>
        </div>
      )}
      {mode === "lost" && (
        <div className="border-t border-line pt-5 space-y-3">
          <Field label="Why was it lost? (optional)">
            <input className={TOUCH_INPUT} value={lostReason} onChange={(e) => setLostReason(e.target.value)} placeholder="Went with a cheaper shop" />
          </Field>
          <div className="flex gap-2">
            <button className="btn min-h-[44px]" onClick={() => setMode("none")}>Cancel</button>
            <button
              className="btn min-h-[44px]" disabled={busy}
              onClick={async () => {
                if (await run(() => updateProject(p.id, { salesStatus: "lost", lostReason: lostReason.trim() }), "Marked lost.")) setMode("none");
              }}
            >
              Confirm lost
            </button>
          </div>
        </div>
      )}
      {canWrite && status === "lost" && (
        <div className="border-t border-line pt-5">
          {p.lostReason && <p className="text-[13px] text-neutral-400 mb-3">Lost: {p.lostReason}</p>}
          <button className="btn min-h-[44px]" disabled={busy} onClick={() => run(() => updateProject(p.id, { salesStatus: "contacted" }), "Reopened.")}>
            <RotateCcw className="w-4 h-4" /> Reopen
          </button>
        </div>
      )}

      {note && <p role="status" className="mt-4 text-[13px] text-neutral-300">{note}</p>}

      {done.length > 0 && (
        <section className="mt-6 border-t border-line pt-5">
          <h3 className="label">History</h3>
          <ul className="space-y-1.5">
            {done.map((t) => (
              <li key={t.id} className="text-[13px] text-neutral-400 flex justify-between gap-3">
                <span className="truncate"><CheckCircle2 className="w-3.5 h-3.5 inline mr-1.5 text-emerald-500" />{t.title}</span>
                <span className="text-neutral-600 shrink-0">{t.doneAt ? new Date(t.doneAt).toLocaleDateString() : ""}</span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </Sheet>
  );
}
