import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { resolveActiveWorkspace } from "@/lib/active-workspace";

// Free shops start on their callback list; pilots keep their production dashboard.
export default async function AppIndex() {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/sign-in");
  const active = await resolveActiveWorkspace(supabase, user.id);
  redirect(active?.plan === "free" ? "/app/followups" : "/app/dashboard");
}
