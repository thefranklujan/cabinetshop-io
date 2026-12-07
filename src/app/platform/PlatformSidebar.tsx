"use client";
import Link from "next/link";
import Brand from "@/components/Brand";
import { usePathname } from "next/navigation";
import {
  LayoutDashboard, Building2, Database, Inbox, Activity, MessageSquarePlus, LogOut,
} from "lucide-react";
import { createClient } from "@/lib/supabase/client";
import { useRouter } from "next/navigation";

const NAV = [
  { href: "/platform", label: "Dashboard", icon: LayoutDashboard },
  { href: "/platform/shops", label: "Shops", icon: Building2 },
  { href: "/platform/database", label: "Shop Database", icon: Database },
  { href: "/platform/inbox", label: "Inbox", icon: Inbox },
  { href: "/platform/feedback", label: "Feedback", icon: MessageSquarePlus },
  { href: "/platform/activity", label: "Activity", icon: Activity },
];

export default function PlatformSidebar({ userEmail }: { userEmail: string }) {
  const pathname = usePathname();
  const router = useRouter();
  const initials = (userEmail || "?").split("@")[0].slice(0, 2).toUpperCase();

  const signOut = async () => {
    const supabase = createClient();
    await supabase.auth.signOut();
    router.push("/sign-in");
    router.refresh();
  };

  return (
    <aside className="hidden lg:flex w-[240px] bg-surface border-r border-line flex-col">
      <div style={{ padding: "24px 24px 20px" }}>
        <Link href="/platform" className="flex items-center">
          <Brand />
        </Link>
      </div>

      <nav className="flex-1 overflow-y-auto" style={{ padding: "0 12px" }}>
        <div className="space-y-0.5">
          {NAV.map((item) => {
            const Icon = item.icon;
            const active = pathname === item.href || (item.href !== "/platform" && pathname.startsWith(item.href + "/"));
            const exactActive = item.href === "/platform" && pathname === "/platform";
            const isActive = active || exactActive;
            return (
              <Link
                key={item.href}
                href={item.href}
                className={`flex items-center gap-3 rounded-lg text-[13.5px] font-medium transition ${
                  isActive
                    ? "bg-amber-500/10 text-accent-deep border border-amber-500/20"
                    : "text-body hover:text-ink hover:bg-surface-2 border border-transparent"
                }`}
                style={{ padding: "10px 14px" }}
              >
                <Icon className="w-[17px] h-[17px]" />
                {item.label}
              </Link>
            );
          })}
        </div>
      </nav>

      <div className="p-4 border-t border-line">
        <div className="flex items-center gap-3">
          <div className="w-9 h-9 rounded-full bg-amber-500/20 border border-amber-500/40 grid place-items-center text-accent-deep font-bold text-sm">
            {initials}
          </div>
          <div className="flex-1 min-w-0">
            <div className="text-[13px] font-semibold truncate">{userEmail}</div>
            <div className="text-[11px] text-muted">Platform Admin</div>
          </div>
          <button onClick={signOut} title="Sign out" className="text-muted hover:text-accent-deep">
            <LogOut className="w-4 h-4" />
          </button>
        </div>
      </div>
    </aside>
  );
}
