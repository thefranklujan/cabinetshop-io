"use client";
import { useState } from "react";
import Link from "next/link";
import Brand from "@/components/Brand";
import { Check, ArrowRight } from "lucide-react";

export default function EarlyAccessPage() {
  const [form, setForm] = useState({
    shopName: "", ownerName: "", email: "", phone: "", city: "", state: "", employeeCount: "", website: "",
  });
  const [submitted, setSubmitted] = useState(false);
  const [loading, setLoading] = useState(false);
  const [err, setErr] = useState("");

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!form.shopName || !form.email) return setErr("Shop name and email are required.");
    setLoading(true);
    setErr("");
    try {
      const res = await fetch("/api/early-access", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const body = await res.json();
      if (!res.ok || body?.success !== true) {
        return setErr(body?.error || "We could not confirm your request. Please try again.");
      }
      setSubmitted(true);
    } catch {
      setErr("We could not confirm your request. Please check your connection and try again.");
    } finally {
      setLoading(false);
    }
  };

  if (submitted) {
    return (
      <main className="min-h-screen flex items-center justify-center bg-paper" style={{ padding: "24px" }}>
        <div className="w-full max-w-md text-center">
          <div className="w-16 h-16 rounded-full bg-amber-500/20 border border-amber-500/40 grid place-items-center mx-auto" style={{ marginBottom: "24px" }}>
            <Check className="w-8 h-8 text-accent-deep" />
          </div>
          <h1 className="text-[28px] font-extrabold" style={{ marginBottom: "8px" }}>Setup request received.</h1>
          <p className="text-body text-[15px]" style={{ marginBottom: "24px" }}>
            Your request is saved. You can also start tracking callbacks for free today.
          </p>
          <p className="text-muted text-[13px]" style={{ marginBottom: "32px" }}>
            Free includes contacts and follow-ups for one owner. <Link href="/pricing" className="underline">Compare plans</Link> for team and production tools.
          </p>
          <Link href="/sign-up" className="inline-flex items-center gap-2 text-accent-deep font-semibold text-[14px]">
            Start free <ArrowRight className="w-4 h-4" />
          </Link>
        </div>
      </main>
    );
  }

  return (
    <main className="min-h-screen flex items-center justify-center bg-paper" style={{ padding: "24px" }}>
      <div className="w-full max-w-lg">
        <div className="text-center" style={{ marginBottom: "32px" }}>
          <Link href="/" className="inline-flex items-center" style={{ marginBottom: "24px" }}>
            <Brand />
          </Link>
          <h1 className="text-[32px] font-extrabold tracking-tight" style={{ marginTop: "24px", marginBottom: "8px" }}>
            Request setup help
          </h1>
          <p className="text-body text-[15px]">
            Tell us about your shop for personal setup help. For free callback tracking, <Link href="/sign-up" className="underline">start now</Link>.
          </p>
        </div>

        <form onSubmit={submit} className="card" style={{ padding: "32px" }}>
          <div className="grid grid-cols-2 gap-4">
            <div className="col-span-2">
              <div className="label">Shop Name *</div>
              <input required className="input" value={form.shopName} onChange={(e) => setForm({ ...form, shopName: e.target.value })} placeholder="Acme Cabinet Co" />
            </div>
            <div>
              <div className="label">Your Name</div>
              <input className="input" value={form.ownerName} onChange={(e) => setForm({ ...form, ownerName: e.target.value })} placeholder="John Smith" />
            </div>
            <div>
              <div className="label">Email *</div>
              <input type="email" required className="input" value={form.email} onChange={(e) => setForm({ ...form, email: e.target.value })} placeholder="john@acmecabinets.com" />
            </div>
            <div>
              <div className="label">Phone</div>
              <input className="input" value={form.phone} onChange={(e) => setForm({ ...form, phone: e.target.value })} placeholder="(713) 555-0100" />
            </div>
            <div>
              <div className="label">How many in the shop?</div>
              <select className="input" value={form.employeeCount} onChange={(e) => setForm({ ...form, employeeCount: e.target.value })}>
                <option value="">Select</option>
                <option value="1">Just me</option>
                <option value="2-5">2 to 5</option>
                <option value="6-10">6 to 10</option>
                <option value="11-20">11 to 20</option>
                <option value="20+">20+</option>
              </select>
            </div>
            <div>
              <div className="label">City</div>
              <input className="input" value={form.city} onChange={(e) => setForm({ ...form, city: e.target.value })} placeholder="Houston" />
            </div>
            <div>
              <div className="label">State</div>
              <input className="input" value={form.state} onChange={(e) => setForm({ ...form, state: e.target.value })} placeholder="TX" />
            </div>
            <div className="col-span-2">
              <div className="label">Website (optional)</div>
              <input className="input" value={form.website} onChange={(e) => setForm({ ...form, website: e.target.value })} placeholder="www.acmecabinets.com" />
            </div>
          </div>
          {err && <div className="text-danger text-[12px]" style={{ marginTop: "12px" }}>{err}</div>}
          <button type="submit" className="btn btn-primary w-full justify-center" style={{ marginTop: "24px" }} disabled={loading}>
            {loading ? "Submitting..." : "Request setup help"}
          </button>
          <p className="text-muted text-[11px] text-center" style={{ marginTop: "16px" }}>
            This request does not create an account.
          </p>
        </form>
      </div>
    </main>
  );
}
