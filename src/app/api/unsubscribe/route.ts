export const dynamic = "force-dynamic";
import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";
import { verifyTrackingSignature } from "@/lib/tracking-sig";

export async function GET(request: NextRequest) {
  const email = request.nextUrl.searchParams.get("email");
  const sig = request.nextUrl.searchParams.get("sig");

  if (!email || !sig) {
    return new NextResponse(
      "<html><body style='background:#faf9f5;color:#211f1b;font-family:sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh'><div style='text-align:center'><h1>Invalid request</h1></div></body></html>",
      { headers: { "Content-Type": "text/html" } }
    );
  }

  const valid = verifyTrackingSignature({ email: encodeURIComponent(email) }, sig);
  if (!valid) {
    return new NextResponse(
      "<html><body style='background:#faf9f5;color:#211f1b;font-family:sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh'><div style='text-align:center'><h1>Invalid link</h1></div></body></html>",
      { status: 403, headers: { "Content-Type": "text/html" } }
    );
  }

  const supabase = createClient();
  await supabase.from("email_unsubscribes").upsert({ email: email.toLowerCase() }, { onConflict: "email" });

  return new NextResponse(
    `<html><body style='background:#faf9f5;color:#211f1b;font-family:sans-serif;display:flex;align-items:center;justify-content:center;min-height:100vh'>
      <div style='text-align:center;max-width:400px'>
        <h1 style='font-size:24px;font-weight:800;margin-bottom:12px'>Unsubscribed</h1>
        <p style='color:#49463f;font-size:14px'>You have been removed from CabinetShop.io emails. You will not receive any further marketing messages.</p>
        <a href='https://cabinetshop.io' style='color:#854b08;display:inline-block;margin-top:24px;font-size:14px'>Visit CabinetShop.io</a>
      </div>
    </body></html>`,
    { headers: { "Content-Type": "text/html" } }
  );
}
