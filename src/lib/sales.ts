import type { Project, SalesStatus } from "./types";

/**
 * One rule for every money total in the app (Pipeline, Reports, Clients, dashboard).
 *
 * A project row carries a shop's work from first inquiry to won job. Rows created before
 * sales tracking have no salesStatus ("legacy"): a legacy row past Quote counts as booked,
 * a legacy Quote row counts as open. A lost estimate is neither open nor booked.
 */
type SalesFields = Pick<Project, "stage" | "salesStatus" | "contractTotal" | "wonAmount">;

export function isLost(p: SalesFields): boolean {
  return p.salesStatus === "lost";
}

export function isBooked(p: SalesFields): boolean {
  if (p.salesStatus === "won") return true;
  if (p.salesStatus == null) return p.stage !== "Quote";
  return false;
}

export function isOpen(p: SalesFields): boolean {
  return !isLost(p) && !isBooked(p);
}

/** The amount a booked job counts for: the agreed win amount, else its contract value. */
export function bookedAmount(p: SalesFields): number | null {
  return p.wonAmount ?? p.contractTotal;
}

export type Total = { total: number; counted: number; unknown: number };

/** Sum known amounts; jobs with no amount are counted separately, never as $0. */
export function sumAmounts(amounts: (number | null)[]): Total {
  let total = 0, counted = 0, unknown = 0;
  for (const a of amounts) {
    if (a == null) unknown++;
    else { total += a; counted++; }
  }
  return { total, counted, unknown };
}

export const bookedTotal = (ps: SalesFields[]) => sumAmounts(ps.filter(isBooked).map(bookedAmount));
export const openTotal = (ps: SalesFields[]) => sumAmounts(ps.filter(isOpen).map((p) => p.contractTotal));

export const SALES_STATUS_LABELS: Record<SalesStatus, string> = {
  new: "New",
  contacted: "Contacted",
  estimate_sent: "Estimate sent",
  won: "Won",
  lost: "Lost",
};

/** Display status for any row, including legacy rows without a stored status. */
export function salesStatusOf(p: SalesFields): SalesStatus {
  if (p.salesStatus) return p.salesStatus;
  return p.stage === "Quote" ? "estimate_sent" : "won";
}
