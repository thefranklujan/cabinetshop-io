"use client";
import { useEffect, useMemo, useState } from "react";
import { Plus, Trash2, Mail, Phone, Search, Users } from "lucide-react";
import { PageHeader } from "@/components/frame/Frame";
import { useStore, fmtMoney } from "@/lib/store";
import { bookedTotal, salesStatusOf, SALES_STATUS_LABELS } from "@/lib/sales";
import type { Client } from "@/lib/types";
import NewInquiryDialog from "@/components/crm/NewInquiryDialog";
import InquiryPanel from "@/components/crm/InquiryPanel";
import { Sheet, Field, TOUCH_INPUT, LoadError } from "@/components/crm/ui";

const TYPES: Client["type"][] = ["Homeowner", "Builder", "Designer", "GC"];
const blank = { name: "", type: "Homeowner" as Client["type"], email: "", phone: "", address: "", notes: "" };

export default function ContactsPage() {
  const { clients, projects, plan, loading, loadError, reload, canWrite } = useStore();
  const [q, setQ] = useState("");
  const [creating, setCreating] = useState(false);
  const [adding, setAdding] = useState(false);
  const [openContact, setOpenContact] = useState<string | null>(null);
  const [openInquiry, setOpenInquiry] = useState<string | null>(null);

  useEffect(() => {
    const initial = new URLSearchParams(window.location.search).get("q");
    if (initial) setQ(initial);
  }, []);

  const list = useMemo(() => {
    const needle = q.trim().toLowerCase();
    const digits = needle.replace(/\D/g, "");
    if (!needle) return clients;
    return clients.filter((c) => {
      const inquiries = projects.filter((p) => p.clientId === c.id).map((p) => p.name.toLowerCase());
      return c.name.toLowerCase().includes(needle) ||
        c.email.toLowerCase().includes(needle) ||
        (digits.length >= 3 && c.phone.replace(/\D/g, "").includes(digits)) ||
        inquiries.some((n) => n.includes(needle));
    });
  }, [clients, projects, q]);

  if (loadError) return <><PageHeader title="Contacts" /><LoadError message={loadError} onRetry={reload} /></>;

  const contact = clients.find((c) => c.id === openContact);

  return (
    <>
      <PageHeader
        title="Contacts"
        sub={loading ? "Loading…" : `${clients.length} contacts`}
        action={canWrite ? (
          <div className="flex gap-2">
            <button onClick={() => setCreating(true)} className="btn min-h-[44px]"><Plus className="w-4 h-4" /> Contact</button>
            <button onClick={() => setAdding(true)} className="btn btn-primary min-h-[44px]"><Plus className="w-4 h-4" /> Add inquiry</button>
          </div>
        ) : null}
      />

      <div className="relative max-w-md mb-5">
        <Search className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 text-neutral-500" />
        <input
          aria-label="Search contacts" value={q} onChange={(e) => setQ(e.target.value)}
          placeholder="Name, phone, email or job"
          className={`${TOUCH_INPUT} pl-9`}
        />
      </div>

      {!loading && clients.length === 0 && (
        <div className="card p-10 text-center text-neutral-400 text-[14px] max-w-xl">
          <Users className="w-6 h-6 mx-auto mb-2 text-neutral-600" />
          Your homeowners, builders and designers live here.
          {canWrite ? " Add an inquiry and the contact is saved with it." : ""}
        </div>
      )}
      {!loading && clients.length > 0 && list.length === 0 && (
        <p className="text-neutral-500 text-[14px]">No contact matches “{q}”.</p>
      )}

      <div className="grid md:grid-cols-2 lg:grid-cols-3 gap-3">
        {list.map((c) => {
          const theirs = projects.filter((p) => p.clientId === c.id);
          const booked = bookedTotal(theirs);
          return (
            <button key={c.id} onClick={() => setOpenContact(c.id)} className="card p-4 text-left hover:border-amber-500/30 transition min-h-[44px]">
              <div className="flex items-start justify-between gap-2 mb-2">
                <div className="text-[16px] font-bold text-white truncate">{c.name}</div>
                <span className="chip shrink-0">{c.type}</span>
              </div>
              <div className="space-y-1 text-[13px] text-neutral-400">
                {c.phone && <div className="flex items-center gap-2"><Phone className="w-3.5 h-3.5 text-neutral-600" /> {c.phone}</div>}
                {c.email && <div className="flex items-center gap-2 truncate"><Mail className="w-3.5 h-3.5 text-neutral-600" /> {c.email}</div>}
              </div>
              <div className="flex justify-between pt-3 mt-3 border-t border-neutral-900 text-[12px]">
                <span className="text-neutral-500">{theirs.length} {theirs.length === 1 ? "inquiry or job" : "inquiries and jobs"}</span>
                {plan !== "free" && booked.counted > 0 && <span className="text-amber-500 font-bold">{fmtMoney(booked.total)} won</span>}
              </div>
            </button>
          );
        })}
      </div>

      {creating && <ContactForm onClose={() => setCreating(false)} />}
      {adding && <NewInquiryDialog onClose={() => setAdding(false)} />}
      {contact && !openInquiry && (
        <ContactForm
          contact={contact}
          onClose={() => setOpenContact(null)}
          onOpenInquiry={(id) => setOpenInquiry(id)}
        />
      )}
      {openInquiry && <InquiryPanel projectId={openInquiry} onClose={() => setOpenInquiry(null)} />}
    </>
  );
}

function ContactForm({
  contact, onClose, onOpenInquiry,
}: {
  contact?: Client;
  onClose: () => void;
  onOpenInquiry?: (projectId: string) => void;
}) {
  const { projects, addClient, updateClient, deleteClient, canWrite, canManage } = useStore();
  const [form, setForm] = useState(() => contact ? {
    name: contact.name, type: contact.type, email: contact.email, phone: contact.phone,
    address: contact.address, notes: contact.notes ?? "",
  } : blank);
  const [saving, setSaving] = useState(false);
  const [msg, setMsg] = useState("");
  const [adding, setAdding] = useState(false);
  const set = (k: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) =>
    setForm({ ...form, [k]: e.target.value });

  const save = async () => {
    if (!form.name.trim()) { setMsg("A name or label is required."); return; }
    setSaving(true);
    setMsg("");
    const ok = contact ? await updateClient(contact.id, form) : await addClient(form);
    setSaving(false);
    if (!ok) { setMsg("That didn’t save. Your changes are still here. Try again."); return; }
    if (contact) setMsg("Saved."); else onClose();
  };

  const theirs = contact ? projects.filter((p) => p.clientId === contact.id) : [];

  if (adding && contact) return <NewInquiryDialog contact={contact} onClose={() => setAdding(false)} />;

  return (
    <Sheet title={contact ? contact.name : "New contact"} onClose={onClose}>
      {contact && contact.phone && (
        <a href={`tel:${contact.phone}`} className="btn btn-primary min-h-[44px] mb-5 -mt-2"><Phone className="w-4 h-4" /> Call {contact.phone}</a>
      )}
      <div className="space-y-3">
        <Field label="Name or label"><input className={TOUCH_INPUT} value={form.name} onChange={set("name")} disabled={!canWrite} /></Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Phone"><input className={TOUCH_INPUT} type="tel" inputMode="tel" value={form.phone} onChange={set("phone")} disabled={!canWrite} /></Field>
          <Field label="Type">
            <select className={TOUCH_INPUT} value={form.type} onChange={set("type")} disabled={!canWrite}>
              {TYPES.map((t) => <option key={t}>{t}</option>)}
            </select>
          </Field>
        </div>
        <Field label="Email"><input className={TOUCH_INPUT} type="email" inputMode="email" value={form.email} onChange={set("email")} disabled={!canWrite} /></Field>
        <Field label="Mailing address"><input className={TOUCH_INPUT} value={form.address} onChange={set("address")} disabled={!canWrite} /></Field>
        <Field label="Notes"><textarea className={TOUCH_INPUT} rows={3} value={form.notes} onChange={set("notes")} disabled={!canWrite} /></Field>
      </div>
      {msg && <p role="status" className="mt-4 text-[13px] text-neutral-300">{msg}</p>}
      {canWrite && (
        <div className="flex gap-2 justify-between mt-5">
          {contact && canManage ? (
            <button
              className="btn min-h-[44px] text-red-400"
              onClick={async () => { if (confirm(`Delete ${contact.name}? Their inquiries stay, without a contact.`)) { await deleteClient(contact.id); onClose(); } }}
            >
              <Trash2 className="w-4 h-4" /> Delete
            </button>
          ) : <span />}
          <button className="btn btn-primary min-h-[44px]" onClick={save} disabled={saving}>{saving ? "Saving…" : contact ? "Save contact" : "Create contact"}</button>
        </div>
      )}

      {contact && (
        <section className="mt-6 border-t border-line pt-5">
          <div className="flex items-center justify-between mb-2">
            <h3 className="label !mb-0">Inquiries and jobs</h3>
            {canWrite && <button className="btn min-h-[44px]" onClick={() => setAdding(true)}><Plus className="w-4 h-4" /> Add inquiry</button>}
          </div>
          {theirs.length === 0 && <p className="text-[13px] text-neutral-500">None yet.</p>}
          <ul className="space-y-2">
            {theirs.map((p) => (
              <li key={p.id}>
                <button className="w-full text-left bg-[#0f0f0f] border border-line rounded-lg p-3 min-h-[44px] flex justify-between gap-3" onClick={() => onOpenInquiry?.(p.id)}>
                  <span className="text-[14px] text-white truncate">{p.name}</span>
                  <span className="chip shrink-0">{SALES_STATUS_LABELS[salesStatusOf(p)]}</span>
                </button>
              </li>
            ))}
          </ul>
        </section>
      )}
    </Sheet>
  );
}
