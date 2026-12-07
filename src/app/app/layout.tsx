import { StoreProvider } from "@/lib/store";
import Frame from "@/components/frame/Frame";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { resolveActiveWorkspace } from "@/lib/active-workspace";

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/sign-in");

  // An existing account invited to a shop joins it here, with no second signup.
  await supabase.rpc("accept_my_invites");
  const active = await resolveActiveWorkspace(supabase, user.id);
  if (!active) {
    // A teammate of a shop whose paid plan lapsed is told why, not sent to make a new shop.
    const { data: paused } = await supabase.rpc("my_paused_shops");
    redirect(paused && paused.length > 0 ? "/paused" : "/onboarding");
  }
  // The owner of a lapsed paid shop keeps everything on Free and sees why.
  const lapsed = active.plan === "free" && active.paidThrough ? active.paidThrough : null;

  return (
    <StoreProvider workspaceId={active.id} role={active.role} plan={active.plan}>
      <Frame
        workspaceName={active.name}
        userEmail={user.email || ""}
        role={active.role}
        workspaces={active.all}
        activeWorkspaceId={active.id}
        plan={active.plan}
        lapsedOn={active.role === "owner" ? lapsed : null}
      >
        {children}
      </Frame>
    </StoreProvider>
  );
}
