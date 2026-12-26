import { isOpen } from "./sales";
import type { Project, SalesStatus } from "./types";

export function inquiryDraft(project: Project) {
  return {
    name: project.name,
    description: project.description ?? "",
    amount: project.contractTotal == null ? "" : String(project.contractTotal),
    leadSource: project.leadSource ?? "",
    decisionDate: project.decisionDate ?? "",
  };
}

type Details = { name?: string; description?: string | null; lead_source?: string | null; decision_date?: string | null };
export type SaleEdit =
  | { action: "estimate"; amount: number | null; details: Details }
  | { action: "details"; details: Details }
  | { action: "won"; amount: number | null }
  | { action: "lost"; reason: string }
  | { action: Exclude<SalesStatus, "won" | "lost"> };

// Blank is an intentional unpriced quote. A typo must never clear a price.
export function parseSaleAmount(text: string): number | null | undefined {
  const value = text.trim();
  if (!value) return null;
  if (!/^\$?\s*(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$/.test(value)) return undefined;
  const amount = Number(value.replace(/[$,\s]/g, ""));
  return amount < 10_000_000_000 ? amount : undefined;
}

export function detailsEdit(base: Project, draft: ReturnType<typeof inquiryDraft>, showMoney: boolean): SaleEdit | undefined {
  const details: Details = {};
  const original = inquiryDraft(base);
  if (draft.name.trim() && draft.name.trim() !== original.name) details.name = draft.name.trim();
  if (draft.description !== original.description) details.description = draft.description || null;
  if (showMoney) {
    if (draft.leadSource.trim() !== original.leadSource) details.lead_source = draft.leadSource.trim() || null;
    if (draft.decisionDate !== original.decisionDate) details.decision_date = draft.decisionDate || null;
    if (isOpen(base)) {
      const amount = parseSaleAmount(draft.amount);
      if (amount === undefined) return undefined;
      if (amount !== base.contractTotal) return { action: "estimate", amount, details };
    }
  }
  return { action: "details", details };
}

export function saleParameters(workspace: string, base: Project, edit: SaleEdit, today: string) {
  if (!base.saleRevision) return null;
  return {
    p_workspace: workspace, p_project: base.id, p_revision: base.saleRevision, p_action: edit.action,
    p_amount: "amount" in edit ? edit.amount : null,
    p_sent: edit.action === "estimate" || edit.action === "estimate_sent" ? today : null,
    p_reason: edit.action === "lost" ? edit.reason : null,
    p_details: "details" in edit ? edit.details : {},
  };
}

// A teammate may already have saved another revision between the RPC and reload.
// Never bind a still-open form to a revision it didn't write.
export function savedInquiry(projects: Project[] | undefined, id: string, revision: string) {
  return projects?.find((project) => project.id === id && project.saleRevision === revision);
}
