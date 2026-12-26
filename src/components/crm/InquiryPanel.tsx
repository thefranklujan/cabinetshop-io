"use client";
import { useState } from "react";
import { Phone, CheckCircle2, Trophy, XCircle, RotateCcw } from "lucide-react";
import { useStore, fmtMoney } from "@/lib/store";
import { localDay, dayLabel } from "@/lib/dates";
import { SALES_STATUS_LABELS, salesStatusOf } from "@/lib/sales";
import type { Project, SalesStatus } from "@/lib/types";
import { detailsEdit, inquiryDraft, parseSaleAmount, type SaleEdit } from "@/lib/sale-edit";
import { Sheet, Field, TOUCH_INPUT } from "./ui";

const OPEN_STATUSES: SalesStatus[] = ["new", "contacted", "estimate_sent"];

export default function InquiryPanel({ projectId, onClose }: { projectId: string; onClose: () => void }) {
  const { projects } = useStore();
  const project = projects.find((x) => x.id === projectId);
  return project ? <InquiryEditor key={projectId} initial={project} onClose={onClose} /> : null;
}

function InquiryEditor({ initial, onClose }: { initial: Project; onClose: () => void }) {
  const { clients, tasks, members, activity, plan, canWrite, reload, addTask, updateTask, saveSale, latestInquiry } = useStore();
  // Callback saves also reload the store. Freeze the inquiry with its draft until
  // this editor receives its own save receipt or the user requests a fresh copy.
  const [p, setBase] = useState(initial);
  const [draft, setDraft] = useState(() => inquiryDraft(initial));
  const [latest, setLatest] = useState<Project | null>(null);
  const [conflict, setConflict] = useState("");
  const client = clients.find((c) => c.id === p.clientId);
  const today = localDay();

  const [assignee, setAssignee] = useState("");
  const [nextDate, setNextDate] = useState(localDay(1));
  const [nextTitle, setNextTitle] = useState("");
  const [mode, setMode] = useState<"none" | "won" | "lost">("none");
  const [wonAmount, setWonAmount] = useState(p?.contractTotal == null ? "" : String(p.contractTotal));
  const [lostReason, setLostReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [note, setNote] = useState("");

  const status = salesStatusOf(p);
  // Pro and above track estimates; Free is the callback list only.
  const showMoney = plan !== "free";
  const locked = busy || !!conflict;
  const edit = detailsEdit(p, draft, showMoney);
  const dirty = !edit || edit.action !== "details" || Object.keys(edit.details).length > 0;
  const agreed = showMoney ? parseSaleAmount(wonAmount) : null;
  const memberEmail = (id?: string) => members.find((m) => m.userId === id)?.email.split("@")[0];
  const estimates = activity
    .filter((a) => a.projectId === p.id && (a.verb === "estimate_logged" || a.verb === "estimate_revised"))
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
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

  const save = async (change: SaleEdit, message: string) => {
    if (locked) return;
    setBusy(true);
    setNote("");
    try {
      const result = await saveSale(p, change);
      if (result === "error") { setNote("Couldn’t confirm the save. Check the latest version before retrying."); return; }
      if (result === "conflict" || result === "changed") {
        setLatest(await latestInquiry(p.id));
        setConflict(result === "conflict"
          ? "This inquiry changed. Your edits weren’t saved."
          : "Saved, then changed again. Review the latest version before editing.");
        return;
      }
      setBase(result);
      setDraft(inquiryDraft(result));
      setMode("none");
      setNote(message);
    } finally {
      setBusy(false);
    }
  };

  const discardAndReload = async () => {
    setBusy(true);
    try {
      const latest = (await reload())?.find((row) => row.id === p.id);
      if (!latest) return;
      setBase(latest);
      setDraft(inquiryDraft(latest));
      setConflict("");
      setLatest(null);
      setMode("none");
      setLostReason("");
      setNote("Loaded the latest version.");
    } finally {
      setBusy(false);
    }
  };

  const addCallback = async () => {
    if (await run(() => addTask({
      projectId: p.id, title: nextTitle.trim() || "Call back", dueDate: nextDate,
      status: "open", priority: "Normal", isBlocker: false, kind: "callback",
      ...(assignee ? { ownerUserId: assignee } : {}),
    }), "Callback scheduled.")) setNextTitle("");
  };

  return (
    <Sheet title={p.name} onClose={onClose}>
      <div className="flex items-center justify-between gap-3 mb-5 -mt-2">
        <div className="min-w-0">
          <div className="text-ink font-semibold truncate">{client?.name ?? "No contact"}</div>
          <span className={`chip mt-1 ${status === "won" ? "chip-accent" : ""}`}>{SALES_STATUS_LABELS[status]}</span>
          {p.wonAt && (
            <span className="text-[12px] text-muted ml-2">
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
        {open.length === 0 && <p className="text-[13px] text-muted mb-2">No callback scheduled.</p>}
        <ul className="space-y-2 mb-3">
          {open.map((t) => (
            <li key={t.id} className="flex flex-wrap items-center gap-2 bg-surface-2 border border-line rounded-lg p-2">
              <div className="basis-full sm:basis-0 sm:flex-1 min-w-0 pl-1">
                <div className="text-[14px] text-ink truncate">
                  {t.title}{showMoney && t.ownerUserId && members.length > 1 ? <span className="text-muted"> · {memberEmail(t.ownerUserId)}</span> : null}
                </div>
                <div className={`text-[12px] ${t.dueDate && t.dueDate < today ? "text-danger" : "text-muted"}`}>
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
            {showMoney && members.length > 1 && (
              <select aria-label="Who calls" className="input w-full sm:w-[160px] text-[16px] sm:text-[13px] min-h-[44px]" value={assignee} onChange={(e) => setAssignee(e.target.value)}>
                <option value="">Anyone</option>
                {members.map((m) => <option key={m.userId} value={m.userId}>{m.email.split("@")[0]}</option>)}
              </select>
            )}
            <button className="btn min-h-[44px]" disabled={busy || !nextDate} onClick={addCallback}>Schedule</button>
          </div>
        )}
      </section>

      <fieldset className="mb-6 space-y-3 min-w-0" disabled={busy || mode !== "none"}>
        <h3 className="label">Details</h3>
        <Field label="What they want">
          <input className={TOUCH_INPUT} value={draft.name} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, name: e.target.value })} />
        </Field>
        <Field label="Notes">
          <textarea className={TOUCH_INPUT} rows={3} value={draft.description} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, description: e.target.value })} />
        </Field>
        {showMoney && (
          <>
            <Field label="Estimate amount (leave blank if not priced)">
              <input className={TOUCH_INPUT} inputMode="decimal" value={draft.amount} disabled={!canWrite || !OPEN_STATUSES.includes(status)} onChange={(e) => setDraft({ ...draft, amount: e.target.value })} placeholder="$" />
            </Field>
            <div className="grid sm:grid-cols-2 gap-3">
              <Field label="How they found you">
                <input className={TOUCH_INPUT} value={draft.leadSource} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, leadSource: e.target.value })} placeholder="Referral, website, showroom…" />
              </Field>
              <Field label="Deciding by">
                <input type="date" className={TOUCH_INPUT} value={draft.decisionDate} disabled={!canWrite} onChange={(e) => setDraft({ ...draft, decisionDate: e.target.value })} />
              </Field>
            </div>
          </>
        )}
        {canWrite && OPEN_STATUSES.includes(status) && (
          <Field label="Status">
            <select
              className={TOUCH_INPUT} value={status}
              disabled={locked || dirty}
              onChange={(e) => save({ action: e.target.value as "new" | "contacted" | "estimate_sent" }, "Status updated.")}
            >
              {OPEN_STATUSES.map((s) => <option key={s} value={s}>{SALES_STATUS_LABELS[s]}</option>)}
            </select>
          </Field>
        )}
        {!edit && <p role="alert" className="text-danger text-[13px]">Enter a valid dollar amount with up to two decimal places.</p>}
        {canWrite && <button className="btn min-h-[44px]" disabled={locked || !edit} onClick={() => edit && save(edit, "Saved.")}>Save details</button>}
        {canWrite && dirty && !conflict && <p className="text-muted text-[13px]">Save details before changing status.</p>}
      </fieldset>

      {canWrite && OPEN_STATUSES.includes(status) && mode === "none" && (
        <div className="flex gap-2 flex-wrap border-t border-line pt-5">
          <button className="btn btn-primary min-h-[44px]" disabled={locked || dirty} onClick={() => { setWonAmount(p.contractTotal == null ? "" : String(p.contractTotal)); setMode("won"); }}><Trophy className="w-4 h-4" /> Mark won</button>
          <button className="btn min-h-[44px]" disabled={locked || dirty} onClick={() => setMode("lost")}><XCircle className="w-4 h-4" /> Mark lost</button>
        </div>
      )}
      {mode === "won" && (
        <div className="border-t border-line pt-5 space-y-3">
          {showMoney && (
            <Field label="Agreed amount">
              <input className={TOUCH_INPUT} inputMode="decimal" value={wonAmount} disabled={busy} onChange={(e) => setWonAmount(e.target.value)} placeholder="$" />
            </Field>
          )}
          {agreed === undefined && <p role="alert" className="text-danger text-[13px]">Enter a valid agreed amount with up to two decimal places.</p>}
          <div className="flex gap-2">
            <button className="btn min-h-[44px]" disabled={busy} onClick={() => setMode("none")}>Cancel</button>
            <button
              className="btn btn-primary min-h-[44px]" disabled={locked || agreed === undefined}
              onClick={() => agreed !== undefined && save({ action: "won", amount: agreed }, "Marked won.")}
            >
              <Trophy className="w-4 h-4" /> Confirm win
            </button>
          </div>
        </div>
      )}
      {mode === "lost" && (
        <div className="border-t border-line pt-5 space-y-3">
          <Field label="Why was it lost? (optional)">
            <input className={TOUCH_INPUT} value={lostReason} disabled={busy} onChange={(e) => setLostReason(e.target.value)} placeholder="Went with a cheaper shop" />
          </Field>
          <div className="flex gap-2">
            <button className="btn min-h-[44px]" disabled={busy} onClick={() => setMode("none")}>Cancel</button>
            <button
              className="btn min-h-[44px]" disabled={locked}
              onClick={() => save({ action: "lost", reason: lostReason.trim() }, "Marked lost.")}
            >
              Confirm lost
            </button>
          </div>
        </div>
      )}
      {canWrite && status === "lost" && (
        <div className="border-t border-line pt-5">
          {p.lostReason && <p className="text-[13px] text-body mb-3">Lost: {p.lostReason}</p>}
          <button className="btn min-h-[44px]" disabled={locked || dirty} onClick={() => save({ action: "contacted" }, "Reopened.")}>
            <RotateCcw className="w-4 h-4" /> Reopen
          </button>
        </div>
      )}

      {conflict && (
        <div role="alert" className="mt-4 space-y-2 text-[14px] text-body">
          <p className="font-semibold">{conflict}</p>
          {latest ? (
            <>
              <p>
                Latest saved status · {SALES_STATUS_LABELS[salesStatusOf(latest)]}
                {showMoney && <> · {latest.contractTotal == null ? "Unpriced" : latest.contractTotal.toLocaleString("en-US", { style: "currency", currency: "USD" })}</>}
              </p>
              <details>
                <summary className="cursor-pointer">Latest saved details</summary>
                <p>{latest.name}</p>
                <p className="whitespace-pre-wrap break-words">{latest.description || "No notes"}</p>
                {showMoney && <p>{latest.leadSource || "No lead source"} · {latest.decisionDate || "No decision date"}</p>}
              </details>
            </>
          ) : <p>Couldn’t load the latest inquiry.</p>}
          <p>Copy any changes you want to keep before reloading.</p>
          <button className="btn min-h-[44px]" disabled={busy} onClick={discardAndReload}>Discard draft and reload</button>
        </div>
      )}
      {note && <p role="status" className="mt-4 text-[13px] text-body">{note}</p>}

      {showMoney && estimates.length > 0 && (
        <section className="mt-6 border-t border-line pt-5">
          <h3 className="label">Estimate history</h3>
          <ul className="space-y-1.5">
            {estimates.map((a) => {
              const from = a.detail.from as number | null, to = a.detail.to as number | null;
              return (
                <li key={a.id} className="text-[13px] text-body flex justify-between gap-3">
                  <span className="truncate">
                    {a.verb === "estimate_logged" ? `Estimate ${fmtMoney(to)}` : `Revised ${fmtMoney(from)} → ${fmtMoney(to)}`}
                    {a.actorUserId && members.length > 1 ? ` · ${memberEmail(a.actorUserId) ?? ""}` : ""}
                  </span>
                  <span className="text-muted shrink-0">{new Date(a.createdAt).toLocaleDateString()}</span>
                </li>
              );
            })}
          </ul>
        </section>
      )}

      {done.length > 0 && (
        <section className="mt-6 border-t border-line pt-5">
          <h3 className="label">History</h3>
          <ul className="space-y-1.5">
            {done.map((t) => (
              <li key={t.id} className="text-[13px] text-body flex justify-between gap-3">
                <span className="truncate"><CheckCircle2 className="w-3.5 h-3.5 inline mr-1.5 text-ok" />{t.title}</span>
                <span className="text-muted shrink-0">{t.doneAt ? new Date(t.doneAt).toLocaleDateString() : ""}</span>
              </li>
            ))}
          </ul>
        </section>
      )}
    </Sheet>
  );
}
