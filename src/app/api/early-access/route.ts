export const dynamic = "force-dynamic";
import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { sendLeadToStudio } from "@/lib/studioLeads";

// Lead capture goes through submit_early_access(), a SECURITY DEFINER function
// that validates, rate-limits, and owns the write. This route returns success
// ONLY when the database confirmed the write — the old version swallowed every
// error and told dropped leads they were on the list.
export async function POST(request: NextRequest) {
  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: "Invalid request" }, { status: 400 });
  }

  const s = (v: unknown, max: number) =>
    typeof v === "string" ? v.trim().slice(0, max) : "";
  const shopName = s(body.shopName, 200);
  const email = s(body.email, 320);
  if (!shopName || !email) {
    return NextResponse.json({ error: "Shop name and email are required" }, { status: 400 });
  }

  const ownerName = s(body.ownerName, 200);
  const phone = s(body.phone, 50);
  const city = s(body.city, 100);
  const state = s(body.state, 50);
  const employeeCount = s(body.employeeCount, 20);
  const website = s(body.website, 300);

  const supabase = createClient();
  const { error } = await supabase.rpc("submit_early_access", {
    p_shop_name: shopName,
    p_owner_name: ownerName || null,
    p_email: email,
    p_phone: phone || null,
    p_city: city || null,
    p_state: state || null,
    p_employee_count: employeeCount || null,
    p_website: website || null,
  });

  if (error) {
    console.error("early-access submit failed:", error.message);
    const friendly = error.message.includes("too many requests")
      ? "Too many requests from this email. Please try again in an hour."
      : error.message.includes("invalid")
        ? "Please check the shop name and email and try again."
        : "We could not save your request. Please email hello@cabinetshop.io and we will set you up directly.";
    return NextResponse.json({ error: friendly }, { status: error.message.includes("invalid") ? 400 : 502 });
  }

  // Also a lead in Studio (no-op without STUDIO_INTAKE_KEY). Its failure is
  // logged, never shown: the request is already saved above.
  await sendLeadToStudio({
    name: ownerName || shopName,
    email,
    company: shopName,
    message: "Early access request",
    source: "cabinetshop.io/early-access",
    details: [
      ["Phone", phone],
      ["City", city],
      ["State", state],
      ["Employees", employeeCount],
      ["Website", website],
    ],
  });

  return NextResponse.json({ success: true });
}
