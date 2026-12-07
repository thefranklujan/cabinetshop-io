import { describe, it, expect } from "vitest";
import { effectivePlan, planAllows } from "@/lib/plans";

const today = "2026-12-07";

describe("effectivePlan (mirrors plan_tier in the database)", () => {
  it("keeps Free as Free", () => expect(effectivePlan("free", null, today)).toBe("free"));
  it("gives Pro while paid through today or later", () => {
    expect(effectivePlan("pro", "2026-12-07", today)).toBe("pro");
    expect(effectivePlan("pro", "2027-01-07", today)).toBe("pro");
  });
  it("drops a lapsed or undated Pro or Max to Free", () => {
    expect(effectivePlan("pro", "2026-12-06", today)).toBe("free");
    expect(effectivePlan("max", null, today)).toBe("free");
  });
  it("gives Max every module", () => expect(effectivePlan("max", "2027-01-01", today)).toBe("full"));
  it("leaves pilots untouched, with no expiry", () => {
    for (const p of ["starter", "shop", "scale"]) expect(effectivePlan(p, null, today)).toBe("full");
  });
});

describe("planAllows", () => {
  it("Free opens only follow-ups, contacts and settings", () => {
    expect(planAllows("free", "/app/followups")).toBe(true);
    expect(planAllows("free", "/app/pipeline")).toBe(false);
    expect(planAllows("free", "/app/team")).toBe(false);
  });
  it("Pro adds pipeline, jobs and team but not production", () => {
    expect(planAllows("pro", "/app/pipeline")).toBe(true);
    expect(planAllows("pro", "/app/jobs")).toBe(true);
    expect(planAllows("pro", "/app/team")).toBe(true);
    expect(planAllows("pro", "/app/board")).toBe(false);
  });
  it("never locks the /app redirect", () => expect(planAllows("free", "/app")).toBe(true));
  it("does not open a look-alike path", () => expect(planAllows("pro", "/app/jobsx")).toBe(false));
});
