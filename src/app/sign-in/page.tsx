"use client";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import Link from "next/link";
import Brand from "@/components/Brand";
import { createClient } from "@/lib/supabase/client";

export default function SignIn() {
  const router = useRouter();
  const supabase = createClient();
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [err, setErr] = useState("");
  const [loading, setLoading] = useState(false);
  // Sign-up redirects here with ?confirm=1 when email confirmation is required.
  // Read it from window (not useSearchParams) to avoid a Suspense boundary at prerender.
  const [needsConfirm, setNeedsConfirm] = useState(false);
  useEffect(() => {
    setNeedsConfirm(new URLSearchParams(window.location.search).get("confirm") === "1");
  }, []);

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setLoading(true);
    setErr("");
    const { error } = await supabase.auth.signInWithPassword({ email, password });
    if (error) {
      setLoading(false);
      return setErr(error.message);
    }
    // Join any shop that invited this email before the first screen loads, so the
    // shop switcher shows it right away. The app layout also does this on every visit.
    await supabase.rpc("accept_my_invites");
    setLoading(false);
    router.push("/app");
    router.refresh();
  };

  return (
    <main className="min-h-screen flex items-center justify-center px-6 bg-paper">
      <div className="w-full max-w-md">
        <Link href="/" className="flex items-center mb-10 justify-center">
          <Brand />
        </Link>
        <div className="card p-8">
          <h1 className="text-2xl font-extrabold mb-1">Sign in</h1>
          <p className="text-muted text-[13px] mb-6">Welcome back to your shop.</p>
          {needsConfirm && (
            <div className="mb-5 rounded-lg border border-warn/30 bg-warn/10 px-4 py-3 text-warn">
              Almost there. Check your email for a confirmation link, then sign in below.
            </div>
          )}
          <form onSubmit={submit} className="space-y-4">
            <div>
              <div className="label">Email</div>
              <input type="email" required className="input" value={email} onChange={(e) => setEmail(e.target.value)} />
            </div>
            <div>
              <div className="label">Password</div>
              <input type="password" required className="input" value={password} onChange={(e) => setPassword(e.target.value)} />
            </div>
            {err && <div className="text-danger text-[12px]">{err}</div>}
            <button type="submit" className="btn btn-primary w-full justify-center" disabled={loading}>
              {loading ? "Signing in…" : "Sign In →"}
            </button>
          </form>
          <div className="mt-6 text-center text-[12px] text-muted">
            New shop?{" "}
            <Link href="/sign-up" className="text-accent-deep font-semibold">
              Create account
            </Link>
          </div>
        </div>
      </div>
    </main>
  );
}
