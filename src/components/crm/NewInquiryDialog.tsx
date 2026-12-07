"use client";
import { useState } from "react";
import { useStore } from "@/lib/store";
import { localDay } from "@/lib/dates";
import type { Client } from "@/lib/types";
import { Sheet, Field, TOUCH_INPUT } from "./ui";

/**
 * Save a caller in one step: who they are, what they want, and when to call back.
 * The draft stays on screen until the save succeeds, and the button is disabled while
 * saving so a double tap cannot create a second inquiry.
 */
export default function NewInquiryDialog({
  onClose,
  onSaved,
  contact,
}: {
  onClose: () => void;
  onSaved?: (projectId: string) => void;
  /** when set, the inquiry is added for this existing contact */
  contact?: Client;
}) {
  const { createInquiry } = useStore();
  const [form, setForm] = useState({
    clientName: "", clientPhone: "", clientEmail: "", clientType: "Homeowner" as Client["type"],
    inquiryName: "", request: "", callbackDate: localDay(1), callbackTitle: "",
  });
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const set = (k: keyof typeof form) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) =>
    setForm({ ...form, [k]: e.target.value });

  const save = async () => {
    if (!contact && !form.clientName.trim()) {
      setError("Add a name or a label, like “Walk-in, blue truck”.");
      return;
    }
    setSaving(true);
    setError("");
    const id = await createInquiry({
      clientId: contact?.id,
      clientName: form.clientName,
      clientPhone: form.clientPhone,
      clientEmail: form.clientEmail,
      clientType: form.clientType,
      inquiryName: form.inquiryName || (contact ? `${contact.name} inquiry` : `${form.clientName.trim()} inquiry`),
      request: form.request,
      callbackDate: form.callbackDate || undefined,
      callbackTitle: form.callbackTitle,
    });
    setSaving(false);
    if (!id) {
      setError("That didn’t save. Your entry is still here. Check your connection and try again.");
      return;
    }
    onSaved?.(id);
    onClose();
  };

  return (
    <Sheet title={contact ? `New inquiry for ${contact.name}` : "Add inquiry"} onClose={onClose}>
      <div className="space-y-3">
        {!contact && (
          <>
            <Field label="Name or label">
              <input autoFocus className={TOUCH_INPUT} value={form.clientName} onChange={set("clientName")} placeholder="Sarah Miller" />
            </Field>
            <div className="grid grid-cols-2 gap-3">
              <Field label="Phone">
                <input className={TOUCH_INPUT} type="tel" inputMode="tel" value={form.clientPhone} onChange={set("clientPhone")} />
              </Field>
              <Field label="Type">
                <select className={TOUCH_INPUT} value={form.clientType} onChange={set("clientType")}>
                  <option>Homeowner</option><option>Builder</option><option>Designer</option><option>GC</option>
                </select>
              </Field>
            </div>
            <Field label="Email (optional)">
              <input className={TOUCH_INPUT} type="email" inputMode="email" value={form.clientEmail} onChange={set("clientEmail")} />
            </Field>
          </>
        )}
        <Field label="What do they want?">
          <input className={TOUCH_INPUT} value={form.inquiryName} onChange={set("inquiryName")} placeholder="Walnut kitchen" autoFocus={!!contact} />
        </Field>
        <Field label="Notes (optional)">
          <textarea className={TOUCH_INPUT} rows={2} value={form.request} onChange={set("request")} placeholder="Wants the island priced separately" />
        </Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Call back on">
            <input className={TOUCH_INPUT} type="date" value={form.callbackDate} onChange={set("callbackDate")} />
          </Field>
          <Field label="Next step">
            <input className={TOUCH_INPUT} value={form.callbackTitle} onChange={set("callbackTitle")} placeholder="Call back" />
          </Field>
        </div>
        <p className="text-[12px] text-neutral-500">Clear the date to save it under “Needs a next step”.</p>
      </div>
      {error && <p role="alert" className="mt-4 text-[13px] text-red-400">{error}</p>}
      <div className="flex gap-2 justify-end mt-6">
        <button className="btn min-h-[44px]" onClick={onClose}>Cancel</button>
        <button className="btn btn-primary min-h-[44px]" onClick={save} disabled={saving} aria-busy={saving}>
          {saving ? "Saving…" : "Save inquiry"}
        </button>
      </div>
    </Sheet>
  );
}
