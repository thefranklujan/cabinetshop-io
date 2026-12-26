"use client";

import { useState } from "react";
import { CalendarPlus, CheckCircle2, RotateCcw } from "lucide-react";

const steps = [
  { group: "Today", note: "Call about the island estimate", hint: "Just spoke to Ana? Mark the call done.", action: "Done", icon: CheckCircle2 },
  { group: "Needs a next step", note: "Pick a callback day", hint: "Ana wants a day to think. Schedule another call.", action: "Call tomorrow", icon: CalendarPlus },
  { group: "Upcoming", note: "Tomorrow · Follow up on the island", hint: "Ana is on tomorrow’s list. The inquiry stays open.", action: "Try again", icon: RotateCcw },
];

export default function CallbackDemo() {
  const [index, setIndex] = useState(0);
  const { group, note, hint, action, icon: Icon } = steps[index];
  return (
    <section aria-label="Interactive example" className="card overflow-hidden shadow-lg shadow-ink/5">
      <div className="flex items-center justify-between p-5 sm:px-7 border-b border-line">
        <h2 className="text-2xl font-bold">Follow-ups</h2>
        <span className="text-xs font-mono text-muted">Sample shop</span>
      </div>
      <div className="p-5 sm:p-7 bg-surface-2">
          <div className="label text-danger">Overdue · 1</div>
          <div className="card p-4">
            <strong>West End Builders</strong>
            <p className="text-sm text-body mt-1">Mudroom built-ins</p>
            <p className="text-sm text-muted">Yesterday · Confirm site measurements</p>
          </div>
        <div className="mt-5" aria-live="polite" aria-atomic="true">
          <div className="label text-accent-deep">{group} · 1</div>
          <div className="card p-4 border-l-4 border-l-amber-500">
            <strong>Ana Reyes</strong>
            <p className="text-sm text-body mt-1">White oak kitchen</p>
            <p className="text-sm text-muted">{note}</p>
          </div>
          <p className="mt-5 text-sm text-body">{hint}</p>
        </div>
        <button type="button" onClick={() => setIndex((index + 1) % steps.length)} className="btn mt-3 min-h-[44px] bg-surface">
          <Icon className="w-4 h-4" />{action}
        </button>
      </div>
    </section>
  );
}
