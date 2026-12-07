import { StoreProvider } from "@/lib/store";
import Frame from "@/components/frame/Frame";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { resolveActiveWorkspace } from "@/lib/active-workspace";

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  const supabase = createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/sign-in");

  const active = await resolveActiveWorkspace(supabase, user.id);
  if (!active) redirect("/onboarding");

  return (
    <StoreProvider workspaceId={active.id} role={active.role} plan={active.plan}>
      <Frame
        workspaceName={active.name}
        userEmail={user.email || ""}
        role={active.role}
        workspaces={active.all}
        activeWorkspaceId={active.id}
        plan={active.plan}
      >
        {children}
      </Frame>
    </StoreProvider>
  );
}
