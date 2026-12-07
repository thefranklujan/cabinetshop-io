/**
 * What a shop can use. Mirrors public.plan_tier() in the database, which is the real
 * enforcement (RLS); this copy only decides what the screens show.
 *
 *   free                  one owner, callback CRM
 *   pro   + paid_through  estimates, pipeline, simple jobs, team
 *   max   + paid_through  every module
 *   starter|shop|scale    existing pilots: every module, no expiry
 *
 * A paid plan whose paid-through date has passed acts as Free.
 */
export type Plan = "free" | "pro" | "full";

export function effectivePlan(plan: string | null | undefined, paidThrough: string | null | undefined, today: string): Plan {
  if (plan === "free") return "free";
  if (plan === "pro" || plan === "max") {
    if (!paidThrough || paidThrough < today) return "free";
    return plan === "pro" ? "pro" : "full";
  }
  return "full";
}

/** Today in the server's UTC calendar, matching current_date in the database. */
export const utcToday = (now = new Date()) => now.toISOString().slice(0, 10);

/** Screens each plan opens. Anything not listed is a "full" (Max or pilot) module. */
export const PLAN_PATHS: Record<Exclude<Plan, "full">, string[]> = {
  free: ["/app/followups", "/app/clients", "/app/settings"],
  pro: ["/app/followups", "/app/pipeline", "/app/clients", "/app/jobs", "/app/team", "/app/settings"],
};

export function planAllows(plan: Plan, pathname: string): boolean {
  if (plan === "full") return true;
  if (pathname === "/app") return true;
  return PLAN_PATHS[plan].some((p) => pathname === p || pathname.startsWith(p + "/"));
}

export const PLAN_HOME: Record<Plan, string> = {
  free: "/app/followups",
  pro: "/app/followups",
  full: "/app/dashboard",
};
