"use client";
import { useState } from "react";

// Real contact capture: posts to /api/contact (durable contact_messages table,
// triaged at /platform/inbox). Failure is surfaced with a direct email fallback,
// never a fake success.
const inquiries = {
  Pro: "I’m interested in Pro for tracking estimates, managing jobs and working with my team. Could you share pricing and setup details?",
  Max: "I’m interested in Max for managing production, materials and cut lists. Could you share pricing and setup details?",
};

export default function ContactForm({ plan }: { plan?: keyof typeof inquiries }) {
  const [form, setForm] = useState({ name: "", shopName: "", email: "", message: plan ? inquiries[plan] : "" });
  const [state, setState] = useState<"idle" | "sending" | "sent" | "error">("idle");
  const [err, setErr] = useState("");

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!form.email.trim() || !form.message.trim()) {
      setErr("Email and message are required.");
      return;
    }
    setState("sending");
    setErr("");
    try {
      const res = await fetch("/api/contact", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const body = await res.json().catch(() => null);
      if (!res.ok || body?.success !== true) {
        setErr(body?.error || "We could not save your message. Please email hello@cabinetshop.io directly.");
        setState("error");
        return;
      }
      setState("sent");
    } catch {
      setErr("Network problem. Please email hello@cabinetshop.io directly.");
      setState("error");
    }
  };

  if (state === "sent") {
    return (
      <div role="status" className="card p-8 text-center min-w-0">
        <h2 className="text-[20px] font-extrabold mb-2">Message received</h2>
        <p className="text-[14px] text-body">
          We saved your message with the reply address{" "}
          <span className="text-accent-deep break-all">{form.email}</span>.
        </p>
      </div>
    );
  }

  return (
    <form onSubmit={submit} className="card p-5 sm:p-8 space-y-4 min-w-0">
      <h2 className="text-[20px] font-extrabold mb-2">Send us a note</h2>
      {plan && <p className="text-[13px] text-muted">Edit the message below to add your questions.</p>}
      <div className="grid sm:grid-cols-2 gap-3">
        <div>
          <label htmlFor="name" className="label">Your Name</label>
          <input id="name" autoComplete="name" maxLength={200} disabled={state === "sending"} className="input" value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} placeholder="John Smith" />
        </div>
        <div>
          <label htmlFor="shopName" className="label">Shop Name</label>
          <input id="shopName" autoComplete="organization" maxLength={200} disabled={state === "sending"} className="input" value={form.shopName} onChange={(e) => setForm({ ...form, shopName: e.target.value })} placeholder="Acme Cabinet Co" />
        </div>
      </div>
      <div>
        <label htmlFor="email" className="label">Email *</label>
        <input type="email" required id="email" autoComplete="email" maxLength={320} disabled={state === "sending"} className="input" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} placeholder="you@example.com" />
      </div>
      <div>
        <label htmlFor="message" className="label">How can we help? *</label>
        <textarea
          id="message"
          maxLength={5000}
          disabled={state === "sending"}
          required
          className="input"
          rows={5}
          value={form.message}
          onChange={(e) => setForm({ ...form, message: e.target.value })}
          placeholder="Tell us about your shop, your team size, what tools you're using today…"
        />
      </div>
      {err && <div role="alert" className="text-danger text-[12px]">{err}</div>}
      <button
        type="submit"
        disabled={state === "sending"}
        className="bg-amber-500 hover:bg-amber-400 disabled:opacity-60 text-ink font-bold w-full py-3 rounded-lg transition"
      >
        {state === "sending" ? "Sending…" : "Send message →"}
      </button>
      <p className="text-[11px] text-muted text-center">
        Or just email us directly at{" "}
        <a href="mailto:hello@cabinetshop.io" className="text-accent-deep">
          hello@cabinetshop.io
        </a>
      </p>
    </form>
  );
}
