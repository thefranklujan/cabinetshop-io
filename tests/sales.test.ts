import { describe, expect, it } from "vitest";
import { isBooked, isOpen, isLost, bookedTotal, openTotal, salesStatusOf } from "../src/lib/sales";
import { dueBucket, localDay, dayLabel } from "../src/lib/dates";
import type { Project } from "../src/lib/types";

type Row = Pick<Project, "stage" | "salesStatus" | "contractTotal" | "wonAmount">;
const row = (r: Partial<Row>): Row => ({ stage: "Quote", salesStatus: null, contractTotal: null, wonAmount: null, ...r });

describe("booked / open / lost rule", () => {
  it("legacy rows: past Quote is booked, Quote is open", () => {
    expect(isBooked(row({ stage: "Assembly", contractTotal: 18000 }))).toBe(true);
    expect(isOpen(row({ stage: "Quote", contractTotal: 9000 }))).toBe(true);
    expect(salesStatusOf(row({ stage: "Assembly" }))).toBe("won");
  });

  it("new inquiries stay open in any status before a win", () => {
    for (const s of ["new", "contacted", "estimate_sent"] as const) {
      expect(isOpen(row({ salesStatus: s }))).toBe(true);
      expect(isBooked(row({ salesStatus: s }))).toBe(false);
    }
  });

  it("a lost estimate is neither open nor booked; reopening returns it to open", () => {
    const lost = row({ salesStatus: "lost", contractTotal: 12000 });
    expect(isLost(lost)).toBe(true);
    expect(isOpen(lost)).toBe(false);
    expect(isBooked(lost)).toBe(false);
    expect(isOpen({ ...lost, salesStatus: "estimate_sent" })).toBe(true);
  });

  it("Miller Kitchen: $24,000 revised to $25,200 and won counts once at the agreed amount", () => {
    const open = row({ salesStatus: "estimate_sent", contractTotal: 25200 });
    expect(openTotal([open])).toEqual({ total: 25200, counted: 1, unknown: 0 });
    expect(bookedTotal([open]).total).toBe(0);
    const won = { ...open, salesStatus: "won" as const, stage: "Design" as const, wonAmount: 25200 };
    expect(bookedTotal([won]).total).toBe(25200);
    expect(openTotal([won]).total).toBe(0);
  });

  it("a later change order changes contract value but booked uses the agreed win amount", () => {
    const won = row({ salesStatus: "won", stage: "Install", contractTotal: 27000, wonAmount: 25200 });
    expect(bookedTotal([won]).total).toBe(25200);
  });

  it("unknown amounts are counted separately, never as $0; explicit $0 is a real value", () => {
    const t = openTotal([row({ salesStatus: "new" }), row({ salesStatus: "new", contractTotal: 0 }), row({ salesStatus: "new", contractTotal: 5000 })]);
    expect(t).toEqual({ total: 5000, counted: 2, unknown: 1 });
    expect(bookedTotal([row({ salesStatus: "won" })])).toEqual({ total: 0, counted: 0, unknown: 1 });
  });
});

describe("shop-local callback days", () => {
  const now = new Date(2026, 11, 7, 23, 59); // Dec 7, 11:59 pm local
  it("today is the local calendar day, even just before midnight", () => {
    expect(localDay(0, now)).toBe("2026-12-07");
    expect(localDay(1, now)).toBe("2026-12-08");
    expect(localDay(-1, new Date(2026, 0, 1, 0, 1))).toBe("2025-12-31");
  });
  it("buckets overdue, today, upcoming and undated", () => {
    const today = "2026-12-07";
    expect(dueBucket("2026-12-06", today)).toBe("overdue");
    expect(dueBucket("2026-12-07", today)).toBe("today");
    expect(dueBucket("2026-12-08", today)).toBe("upcoming");
    expect(dueBucket("", today)).toBe("undated");
  });
  it("labels nearby days in words", () => {
    expect(dayLabel("2026-12-08", "2026-12-07")).toBe("Tomorrow");
    expect(dayLabel("2026-12-06", "2026-12-07")).toBe("Yesterday");
  });
});
