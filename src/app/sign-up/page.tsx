"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import Brand from "@/components/Brand";
import { createClient } from "@/lib/supabase/client";

export default function SignUp() {
  const router = useRouter();
  const supabase = createClient();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [shopName, setShopName] = useState("");
  const [err, setErr] = useState("");
  const [loading, setLoading] = useState(false);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!shopName.trim()) return setErr("Enter a shop name.");
    setLoading(true);
    setErr("");
    const { data, error } = await supabase.auth.signUp({
      email,
      password,
      options: { data: { shop_name: shopName.trim() } },
    });
    setLoading(false);
    if (error || !data.user) return setErr(error?.message || "Sign up failed");

    // If session exists (email confirmation off), go to app. Otherwise tell user to check email.
    if (data.session) {
      router.push("/app");
      router.refresh();
    } else {
      router.push("/sign-in?confirm=1");
    }
  };

  return (
    <main className="min-h-screen flex items-center justify-center px-6 bg-paper">
      <div className="w-full max-w-md">
        <Link href="/" className="flex items-center mb-10 justify-center">
          <Brand />
        </Link>
        <div className="card p-8">
          <h1 className="text-2xl font-extrabold mb-1">Start your free shop</h1>
          <p className="text-muted text-[13px] mb-6">Track contacts and callbacks free for one owner. No credit card.</p>
          <form onSubmit={submit} className="space-y-4">
            <div>
              <label htmlFor="shop" className="label">Shop Name</label>
              <input id="shop" autoComplete="organization" required className="input" placeholder="Acme Cabinet Co" value={shopName} onChange={(e) => setShopName(e.target.value)} />
            </div>
            <div>
              <label htmlFor="email" className="label">Email</label>
              <input id="email" autoComplete="email" type="email" required className="input" value={email} onChange={(e) => setEmail(e.target.value)} />
            </div>
            <div>
              <label htmlFor="password" className="label">Password</label>
              <input id="password" autoComplete="new-password" type="password" required minLength={6} className="input" value={password} onChange={(e) => setPassword(e.target.value)} />
            </div>
            {err && <div role="alert" className="text-danger text-[12px]">{err}</div>}
            <button type="submit" className="btn btn-primary w-full justify-center" disabled={loading}>
              {loading ? "Creating shop…" : "Create free shop →"}
            </button>
            <p className="text-xs text-muted leading-relaxed">
              By creating a shop you agree to the <Link className="underline" href="/terms">terms</Link>.
              See our <Link className="underline" href="/privacy">privacy policy</Link>.
            </p>
          </form>
          <div className="mt-6 text-center text-[12px] text-muted">
            Already have an account?{" "}
            <Link href="/sign-in" className="text-accent-deep font-semibold">
              Sign in
            </Link>
          </div>
        </div>
      </div>
    </main>
  );
}
