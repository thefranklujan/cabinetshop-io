/**
 * Studio lead forwarder.
 *
 * Studio (studio.craftedsystems.io) is Frank's CRM. Every public lead
 * (contact form, early-access form) is saved in Supabase first, then also
 * created as a lead in Studio, which emails Frank once per lead. A Studio
 * failure never fails the visitor's submission: the lead is already saved.
 *
 * Environment:
 *   STUDIO_INTAKE_KEY   when unset, nothing is sent
 *   STUDIO_INTAKE_URL   optional; default https://studio.craftedsystems.io/api/intake/v1/leads
 */

export interface StudioLead {
  name: string;
  email: string;
  company?: string;
  message: string;
  /** Where the lead came from, e.g. "cabinetshop.io/contact". */
  source: string;
  /** Every other form field, listed as "Label: value" under the message. */
  details?: Array<[string, string | null | undefined]>;
}

const DEFAULT_URL = "https://studio.craftedsystems.io/api/intake/v1/leads";

export function studioMessage(lead: StudioLead): string {
  const lines = (lead.details ?? []).filter(([, v]) => v).map(([k, v]) => `${k}: ${v}`);
  const parts = [lead.message.trim()];
  if (lines.length) parts.push("", "---", ...lines);
  return parts.join("\n").trim().slice(0, 4000);
}

/**
 * Sends the lead to Studio. Returns true when Studio created it, false when
 * Studio is not configured or did not take it. Never throws.
 */
export async function sendLeadToStudio(lead: StudioLead): Promise<boolean> {
  const key = process.env.STUDIO_INTAKE_KEY;
  if (!key) return false;
  try {
    const response = await fetch(process.env.STUDIO_INTAKE_URL || DEFAULT_URL, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${key}`,
        "Content-Type": "application/json",
        "Idempotency-Key": crypto.randomUUID(),
      },
      body: JSON.stringify({
        name: lead.name.slice(0, 200),
        email: lead.email.slice(0, 320),
        company: (lead.company ?? "").slice(0, 200),
        message: studioMessage(lead),
        source: lead.source.slice(0, 120),
      }),
      signal: AbortSignal.timeout(10_000),
    });
    const result = (await response.json().catch(() => ({}))) as { leadId?: string };
    if ((response.status !== 200 && response.status !== 201) || !result.leadId) {
      console.error(`studio lead failed (${lead.source}): status ${response.status}`);
      return false;
    }
    return true;
  } catch (err) {
    const reason = err instanceof Error ? err.name : "error";
    console.error(`studio lead failed (${lead.source}): ${reason}`);
    return false;
  }
}
