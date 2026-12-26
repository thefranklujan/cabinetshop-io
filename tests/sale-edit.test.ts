import { describe, expect, it } from "vitest";
import { detailsEdit, inquiryDraft, parseSaleAmount, saleParameters, savedInquiry } from "../src/lib/sale-edit";
import type { Project } from "../src/lib/types";

const original: Project = {
  id: "job", name: "Kitchen", jobNumber: "", stage: "Quote", clientId: "client",
  contractTotal: 24000, paid: 0, salesStatus: "estimate_sent", saleRevision: "initial",
  startDate: "", dueDate: "", createdAt: "", priority: "Normal",
  description: "Oak", leadSource: "Referral", decisionDate: "2027-01-01",
};

describe("checked inquiry edits", () => {
  it("submits changed details and estimate in one operation with the editor’s original revision", () => {
    const draft = { ...inquiryDraft(original), amount: "$25,200.01", description: "Maple", decisionDate: "" };
    const update = detailsEdit(original, draft, true)!;
    expect(saleParameters("shop", original, update, "2026-12-26")).toEqual({
      p_workspace: "shop", p_project: "job", p_revision: "initial", p_action: "estimate",
      p_amount: 25200.01, p_sent: "2026-12-26", p_reason: null,
      p_details: { description: "Maple", decision_date: null },
    });
    expect(original.description).toBe("Oak");
  });

  it("preserves the difference between a missing price, zero and malformed input", () => {
    expect(parseSaleAmount("")).toBeNull();
    expect(parseSaleAmount("$0.00")).toBe(0);
    for (const text of ["-1", "1.001", "$", "1,0", "1e4", "10,000,000,000.00", "NaN", "Infinity"]) {
      expect(detailsEdit(original, { ...inquiryDraft(original), amount: text }, true)).toBeUndefined();
    }
    expect(detailsEdit(original, { ...inquiryDraft(original), amount: "" }, true)).toMatchObject({ action: "estimate", amount: null });
  });

  it("does not change hidden money, dates or lead source on Free, or prices on closed records", () => {
    const draft = { ...inquiryDraft(original), name: "Island", amount: "13", decisionDate: "", leadSource: "" };
    expect(detailsEdit(original, draft, false)).toEqual({ action: "details", details: { name: "Island" } });
    for (const salesStatus of ["won", "lost"] as const) {
      expect(detailsEdit({ ...original, salesStatus }, draft, true)?.action).toBe("details");
    }
  });

  it("won, lost and status actions never replay an estimate or unsaved details", () => {
    for (const action of ["new", "contacted", "estimate_sent", "lost", "won"] as const) {
      const params = saleParameters("shop", original, { action, reason: "Declined", amount: null }, "2026-12-26");
      expect(params).toMatchObject({ p_revision: "initial", p_action: action, p_details: {}, p_amount: null });
    }
    expect(saleParameters("shop", { ...original, saleRevision: undefined }, { action: "won", amount: 0 }, "")).toBeNull();
  });

  it("accepts only the matching save receipt, including when a second writer saves before reload", () => {
    const mine = { ...original, saleRevision: "mine", contractTotal: 25000 };
    const theirs = { ...mine, saleRevision: "theirs", contractTotal: 26000 };
    expect(savedInquiry([mine], "job", "mine")).toEqual(mine);
    expect(savedInquiry([theirs], "job", "mine")).toBeUndefined();
    expect(savedInquiry([mine], "other", "mine")).toBeUndefined();
    expect(savedInquiry(undefined, "job", "mine")).toBeUndefined();
    expect(saleParameters("shop", mine, { action: "won", amount: null }, "")?.p_revision).toBe("mine");
  });
});
