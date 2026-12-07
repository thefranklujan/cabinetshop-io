import Link from "next/link";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import SignOut from "./SignOut";

// A teammate whose shop's paid plan has lapsed. Their access is paused, not removed:
// it comes back as soon as the shop owner renews.
export default async function Paused() {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/sign-in");
  const { data } = await supabase.rpc("my_paused_shops");
  const shops = (data ?? []) as { workspace_id: string; name: string }[];
  if (shops.length === 0) redirect("/app");

  return (
    <main className="min-h-screen flex items-center justify-center px-6">
      <div className="card p-8 max-w-md w-full">
        <h1 className="text-2xl font-extrabold mb-2">Your access is paused</h1>
        <p className="text-neutral-400 text-[14px] mb-4">
          {shops.map((s) => s.name).join(", ")} {shops.length === 1 ? "is" : "are"} no longer on a plan that
          includes a team. Nothing has been deleted. Your access comes back as soon as the shop owner renews.
        </p>
        <p className="text-neutral-500 text-[13px] mb-6">Signed in as {user.email}</p>
        <Link href="/onboarding" className="btn w-full justify-center min-h-[44px]">Start my own shop instead</Link>
        <div className="mt-2"><SignOut /></div>
      </div>
    </main>
  );
}
