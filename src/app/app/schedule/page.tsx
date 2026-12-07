"use client";
import { PageHeader } from "@/components/frame/Frame";
import { useStore } from "@/lib/store";
import { Plus, Trash2 } from "lucide-react";
import { useState } from "react";

const TYPE_COLOR: Record<string, string> = {
  Measure: "bg-info/15 text-info border-info/30",
  Delivery: "bg-external/15 text-external border-external/30",
  Install: "bg-amber-500/15 text-accent-deep border-amber-500/30",
  "Site Visit": "bg-ok/15 text-ok border-ok/30",
  "Punch List": "bg-danger/15 text-danger border-danger/30",
};

export default function SchedulePage() {
  const { schedule, projects, addScheduleEvent, deleteScheduleEvent, canWrite, canManage } = useStore();
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ projectId: "", type: "Install" as any, date: "", notes: "" });

  // Build a 4-week calendar grid starting from today's week
  const start = new Date();
  start.setDate(start.getDate() - start.getDay());
  const days = Array.from({ length: 28 }, (_, i) => {
    const d = new Date(start);
    d.setDate(start.getDate() + i);
    return d;
  });

  const eventsForDay = (d: Date) => {
    const ymd = d.toISOString().slice(0, 10);
    return schedule.filter((s) => s.date === ymd);
  };

  return (
    <>
      <PageHeader
        title="Schedule"
        sub="Measures, deliveries, installs, site visits, and punch lists."
        action={canWrite ? <button className="btn btn-primary" onClick={() => setOpen(true)}><Plus className="w-4 h-4" /> New Event</button> : null}
      />

      <div className="card p-4 mb-5">
        <div className="grid grid-cols-7 gap-px bg-line rounded-lg overflow-hidden">
          {["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].map((d) => (
            <div key={d} className="bg-surface-2 py-2 text-center text-[11px] font-bold uppercase tracking-wider text-muted">
              {d}
            </div>
          ))}
          {days.map((d) => {
            const events = eventsForDay(d);
            const isToday = d.toDateString() === new Date().toDateString();
            return (
              <div key={d.toISOString()} className={`bg-surface min-h-[100px] p-2 ${isToday ? "ring-1 ring-accent-deep ring-inset" : ""}`}>
                <div className={`text-[11px] font-bold mb-1 ${isToday ? "text-accent-deep" : "text-muted"}`}>
                  {d.getDate()}
                </div>
                <div className="space-y-1">
                  {events.map((e) => {
                    const proj = projects.find((p) => p.id === e.projectId);
                    return (
                      <div
                        key={e.id}
                        className={`px-1.5 py-1 rounded border text-[10px] font-semibold truncate ${TYPE_COLOR[e.type]}`}
                        title={`${e.type} · ${proj?.name || ""} ${e.notes || ""}`}
                      >
                        {e.type} · {proj?.name?.slice(0, 14) || "—"}
                      </div>
                    );
                  })}
                </div>
              </div>
            );
          })}
        </div>
      </div>

      <div className="card overflow-x-auto">
        <table>
          <thead><tr><th>Date</th><th>Type</th><th>Project</th><th>Notes</th><th></th></tr></thead>
          <tbody>
            {schedule.length === 0 && (
              <tr>
                <td colSpan={5} className="text-center py-12 text-muted text-[13px]">
                  Nothing scheduled yet. Measures, deliveries, installs, and site visits land here.
                </td>
              </tr>
            )}
            {[...schedule].sort((a, b) => a.date.localeCompare(b.date)).map((e) => {
              const proj = projects.find((p) => p.id === e.projectId);
              return (
                <tr key={e.id}>
                  <td className="font-bold text-ink">{e.date}</td>
                  <td><span className={`chip ${TYPE_COLOR[e.type]}`}>{e.type}</span></td>
                  <td>{proj?.name || "—"}</td>
                  <td className="text-muted">{e.notes || "—"}</td>
                  <td>{canManage && <button className="text-muted hover:text-danger" onClick={() => deleteScheduleEvent(e.id)}><Trash2 className="w-4 h-4" /></button>}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      {open && (
        <div className="fixed inset-0 bg-ink/40 z-50 flex items-center justify-center p-4" onClick={() => setOpen(false)}>
          <div className="card max-w-lg w-full p-7" onClick={(e) => e.stopPropagation()}>
            <h2 className="text-xl font-bold mb-5">New Schedule Event</h2>
            <div className="space-y-3">
              <div><div className="label">Project</div>
                <select className="input" value={form.projectId} onChange={(e) => setForm({ ...form, projectId: e.target.value })}>
                  <option value="">— Choose —</option>
                  {projects.map((p) => <option key={p.id} value={p.id}>{p.jobNumber ? `${p.jobNumber} · ` : ""}{p.name}</option>)}
                </select>
              </div>
              <div><div className="label">Type</div>
                <select className="input" value={form.type} onChange={(e) => setForm({ ...form, type: e.target.value as any })}>
                  <option>Measure</option><option>Delivery</option><option>Install</option><option>Site Visit</option><option>Punch List</option>
                </select>
              </div>
              <div><div className="label">Date</div><input type="date" className="input" value={form.date} onChange={(e) => setForm({ ...form, date: e.target.value })} /></div>
              <div><div className="label">Notes</div><input className="input" value={form.notes} onChange={(e) => setForm({ ...form, notes: e.target.value })} /></div>
            </div>
            <div className="flex gap-2 justify-end mt-6">
              <button className="btn" onClick={() => setOpen(false)}>Cancel</button>
              <button className="btn btn-primary" onClick={() => { if (form.projectId && form.date) { addScheduleEvent(form); setOpen(false); setForm({ projectId: "", type: "Install", date: "", notes: "" }); } }}>Create Event</button>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
