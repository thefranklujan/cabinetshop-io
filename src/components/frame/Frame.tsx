"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";
import {
  LayoutDashboard, Users, FolderKanban, Trello, Boxes, Scissors,
  ShoppingCart, Clock, Calendar, Receipt, BarChart3, Settings,
  Search, Menu, Plus, LogOut, ListTodo, AlertTriangle, PhoneCall, Lock, Target, Hammer,
} from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { useRouter } from "next/navigation";
import type { WorkspaceRole, Plan } from "@/lib/store";
import FeedbackButton from "@/components/FeedbackButton";
import { planAllows, PLAN_HOME } from "@/lib/plans";

const NAV: { href: string; label: string; icon: typeof Users; manage?: boolean }[] = [
  { href: "/app/followups", label: "Follow-ups", icon: PhoneCall },
  { href: "/app/pipeline", label: "Pipeline", icon: Target },
  { href: "/app/dashboard", label: "Dashboard", icon: LayoutDashboard },
  { href: "/app/board", label: "Production Board", icon: Trello },
  { href: "/app/projects", label: "Projects", icon: FolderKanban },
  { href: "/app/tasks", label: "Tasks", icon: ListTodo },
  { href: "/app/constraints", label: "Constraints", icon: AlertTriangle },
  { href: "/app/clients", label: "Contacts", icon: Users },
  { href: "/app/jobs", label: "Jobs", icon: Hammer },
  { href: "/app/materials", label: "Materials", icon: Boxes },
  { href: "/app/cutlists", label: "Cut Lists", icon: Scissors },
  { href: "/app/orders", label: "Purchase Orders", icon: ShoppingCart },
  { href: "/app/shopfloor", label: "Shop Floor", icon: Clock },
  { href: "/app/schedule", label: "Schedule", icon: Calendar },
  { href: "/app/invoices", label: "Invoices", icon: Receipt },
  { href: "/app/reports", label: "Reports", icon: BarChart3 },
  { href: "/app/team", label: "Team", icon: Users, manage: true },
  { href: "/app/settings", label: "Settings", icon: Settings, manage: true },
];

export default function Frame({
  children,
  workspaceName = "Your Shop",
  userEmail = "",
  role = "viewer",
  workspaces = [],
  activeWorkspaceId = "",
  plan = "full",
  lapsedOn = null,
}: {
  children: React.ReactNode;
  workspaceName?: string;
  userEmail?: string;
  role?: WorkspaceRole;
  workspaces?: { id: string; name: string }[];
  activeWorkspaceId?: string;
  plan?: Plan;
  /** Paid-through date of a paid plan that has ended (owner only). */
  lapsedOn?: string | null;
}) {
  const pathname = usePathname();
  const router = useRouter();
  const [mobileOpen, setMobileOpen] = useState(false);
  const [search, setSearch] = useState("");

  // Team + Settings are owner/admin only; viewers also lose the "New Job" shortcut.
  // (RLS + the store role guards are the authoritative enforcement — this is the UI layer.)
  const canManage = role === "owner" || role === "admin";
  const canWrite = canManage || role === "member";
  const isFree = plan === "free";
  const isFull = plan === "full";
  // Max and pilots track jobs on the Production Board, so the simple Jobs list stays out of their nav.
  const nav = NAV.filter((item) => (!item.manage || canManage) && planAllows(plan, item.href) &&
    !(isFull && item.href === "/app/jobs"));
  // Opening a module outside the plan by direct link shows what it is, not a broken page.
  const lockedPath = !planAllows(plan, pathname);

  // Workspace switcher (only meaningful when the user belongs to >1 shop). Persists the
  // choice in a year-long cookie read by the app layout, then refreshes the server tree.
  const switchWorkspace = (id: string) => {
    if (!id || id === activeWorkspaceId) return;
    document.cookie = `cs_workspace=${id}; path=/; max-age=31536000; samesite=lax`;
    router.refresh();
  };
  const initials = (userEmail || "?")
    .split("@")[0]
    .slice(0, 2)
    .toUpperCase();

  const signOut = async () => {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push("/sign-in");
    router.refresh();
  };

  return (
    <div className="min-h-screen bg-ink text-paper flex">
      {/* Sidebar */}
      <aside
        className={`fixed lg:static inset-y-0 left-0 z-40 w-[260px] bg-[#0b0b0b] border-r border-line flex flex-col transition-transform ${
          mobileOpen ? "translate-x-0" : "-translate-x-full lg:translate-x-0"
        }`}
      >
        <div className="px-6 py-6 border-b border-line">
          <Link href="/app" className="flex items-center gap-2.5 font-extrabold text-[17px]">
            <span className="w-8 h-8 rounded-md bg-ink border border-neutral-800 grid place-items-center">
              <span className="block w-3.5 h-0.5 bg-amber-500 shadow-[0_4px_0_#f59e0b,0_-4px_0_#f59e0b]" />
            </span>
            CabinetShop<span className="text-amber-500">.io</span>
          </Link>
        </div>

        {workspaces.length > 1 && (
          <div className="px-3 pt-3">
            <div className="label px-1 mb-1">Shop</div>
            <select
              value={activeWorkspaceId}
              onChange={(e) => switchWorkspace(e.target.value)}
              className="w-full bg-[#0f0f0f] border border-line rounded-lg px-3 py-2 text-[13px] text-white outline-none focus:border-amber-500"
            >
              {workspaces.map((w) => (
                <option key={w.id} value={w.id}>{w.name}</option>
              ))}
            </select>
          </div>
        )}

        <nav className="flex-1 overflow-y-auto px-3 py-4 space-y-0.5">
          {nav.map((item) => {
            const Icon = item.icon;
            const active = pathname === item.href || pathname.startsWith(item.href + "/");
            return (
              <Link
                key={item.href}
                href={item.href}
                onClick={() => setMobileOpen(false)}
                className={`flex items-center gap-3 px-3.5 py-2.5 rounded-lg text-[13.5px] font-medium transition ${
                  active
                    ? "bg-amber-500/10 text-amber-500 border border-amber-500/20"
                    : "text-neutral-400 hover:text-white hover:bg-neutral-900 border border-transparent"
                }`}
              >
                <Icon className="w-[17px] h-[17px]" />
                {item.label}
              </Link>
            );
          })}
        </nav>

        <div className="p-4 border-t border-line">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-full bg-amber-500/20 border border-amber-500/40 grid place-items-center text-amber-500 font-bold text-sm">
              {initials}
            </div>
            <div className="flex-1 min-w-0">
              <div className="text-[13px] font-semibold truncate">{userEmail || "Owner"}</div>
              <div className="text-[11px] text-neutral-500 truncate">
                {workspaceName} · <span className="capitalize text-neutral-400">{role}</span>
              </div>
            </div>
            <button onClick={signOut} title="Sign out" className="text-neutral-600 hover:text-amber-500">
              <LogOut className="w-4 h-4" />
            </button>
          </div>
        </div>
      </aside>

      {mobileOpen && (
        <div className="fixed inset-0 bg-black/60 z-30 lg:hidden" onClick={() => setMobileOpen(false)} />
      )}

      {/* Main column */}
      <div className="flex-1 min-w-0 flex flex-col">
        {/* Header */}
        <header className="h-[68px] border-b border-line bg-[#0b0b0b]/80 backdrop-blur sticky top-0 z-20 flex items-center px-5 lg:px-8 gap-4">
          <button className="lg:hidden text-neutral-400" onClick={() => setMobileOpen(true)}>
            <Menu className="w-5 h-5" />
          </button>
          <div className="flex-1 max-w-md relative">
            <Search className="w-4 h-4 absolute left-3 top-1/2 -translate-y-1/2 text-neutral-500" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter" && search.trim()) {
                  router.push(`${isFull ? "/app/projects" : "/app/clients"}?q=${encodeURIComponent(search.trim())}`);
                }
              }}
              placeholder={isFull ? "Search jobs or clients… (Enter)" : "Search contacts… (Enter)"}
              className="w-full pl-9 pr-3 py-2.5 bg-[#0f0f0f] border border-line rounded-lg text-[13px] outline-none focus:border-amber-500"
            />
          </div>
          <div className="flex items-center gap-2">
            {canWrite && isFull && (
              <Link href="/app/projects" className="btn">
                <Plus className="w-4 h-4" /> New Job
              </Link>
            )}
          </div>
        </header>

        {/* Content */}
        <main className="flex-1 overflow-y-auto">
          <div className="p-5 lg:p-8 max-w-[1500px] mx-auto w-full">
            {lapsedOn && (
              <div role="status" className="mb-5 rounded-lg border border-amber-500/30 bg-amber-500/10 px-4 py-3 text-[13px] text-amber-200">
                Your paid plan ended on {new Date(lapsedOn + "T00:00:00").toLocaleDateString()}. Your shop is on Free for now:
                everything is kept, and teammates are paused until you renew.
              </div>
            )}
            {lockedPath ? (
              <div className="card p-10 text-center max-w-lg mx-auto mt-10">
                <Lock className="w-6 h-6 mx-auto mb-3 text-amber-500" />
                <h1 className="text-xl font-bold mb-2">Not part of the {isFree ? "Free" : "Pro"} plan</h1>
                <p className="text-neutral-400 text-[14px] mb-6">
                  {isFree
                    ? "Free covers your contacts, inquiries and callbacks. Estimates, the pipeline, jobs and your team come with Pro."
                    : "Pro covers follow-ups, estimates, the pipeline, won jobs and your team. Production tools come with Max."}
                </p>
                <Link href={PLAN_HOME[plan]} className="btn btn-primary">Back to Follow-ups</Link>
              </div>
            ) : children}
          </div>
        </main>

        {/* Footer */}
        <footer className="border-t border-line px-8 py-4 text-[12px] text-neutral-600 flex justify-between flex-wrap gap-2">
          <div>© 2026 Crafted &amp; Company · CabinetShop.io v1.0</div>
          <FeedbackButton workspaceId={activeWorkspaceId} workspaceName={workspaceName} userEmail={userEmail} />
        </footer>
      </div>
    </div>
  );
}

export function PageHeader({ title, sub, action }: { title: string; sub?: string; action?: React.ReactNode }) {
  return (
    <div className="flex items-end justify-between mb-7 flex-wrap gap-4">
      <div>
        <h1 className="text-[28px] font-extrabold tracking-tight">{title}</h1>
        {sub && <p className="text-neutral-500 text-[14px] mt-1">{sub}</p>}
      </div>
      {action}
    </div>
  );
}
