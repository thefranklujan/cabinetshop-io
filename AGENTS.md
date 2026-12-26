# CabinetShop.io

An operating system for custom cabinet shops: clients, quotes, a 13-stage production board,
materials, cut lists, purchase orders, shop-floor time, scheduling, invoices and reporting. Three
surfaces in one Next.js app: the marketing site, the shop app under `/app/*`, and platform admin
under `/platform/*`. `CLAUDE.md` is a symlink to this file.

- **Repo:** thefranklujan/cabinetshop-io
- **Production:** cabinetshop.io. On 2026-12-26 Frank approved both December migrations and
  the manual Free launch from `36a36cf` (Vercel `dpl_6RXjcqhYuPU7UVfYC8AimT17KcoH`).
  All three Starter pilots kept full access. Pro and Max are inquiry-only.
  A push to `main` deploys nothing today. Vercel project `craftedkitchens/app` is linked to
  `homeowners-rep`. Future production releases and any repair of that link wait for Frank.
  Deploy from a clean export of tracked app files to keep the local Supabase stack out of uploads.
  Once the link is repaired, update this line and the headquarters list.
  If this Mac shows domain parking, check authoritative DNS and fetch the branded HTTPS page at that address before reporting an outage.
- **Database changes** reach production as reviewed SQL applied to the Supabase project, with the
  migration and its rollback kept in `supabase/migrations/`. Changing the live database waits for
  Frank.
- **Stack:** Next.js 14.2 (App Router), React 18, TypeScript, Supabase Auth (email and password;
  no Clerk), Supabase Postgres with row level security (no Airtable), Resend for outreach email,
  Tailwind 3.4, Lucide, Vercel. Supabase project ref `ibarpcoigmpnicljeyzu`.
- **Tenant isolation:** enforced in the database. Every shop table is gated by RLS:
  `workspace_id in (select current_workspaces())`, where `current_workspaces()` returns the
  caller's workspaces from `workspace_members`. The client never filters by workspace itself; RLS
  is the source of truth. Platform admin is gated by the `is_platform_admin` RPC.
- **Checks before calling work done:** `npm run check` (lint, typecheck, build) and `npm test`
  (vitest). Smoke script in `docs/SMOKE_TEST.md`.
- **Local testing on Frank’s Mac:** From the repo root, `python3 supabase/.temp/cabinetshop-local/local.py start` runs the isolated Auth, database, API and mail catcher. Run `python3 supabase/.temp/cabinetshop-local/smoke.py` for the two-shop confirmation and contact visibility check. Then `python3 -I supabase/checks/free_crm_check.py` and `python3 -I supabase/checks/pro_access_check.py` for the inquiry, plan and team rules. For browser tests, serve the app at `http://127.0.0.1:57430` with the local stack’s `app.env`, the origin allowed by the gateway. Export `LC_ALL=en_US.UTF-8` first, or the local Postgres can refuse to start. Stop the dev server before `npm run build`: both write `.next`, and the dev server then serves stale pages.
- **Plans:** `free` gets the callback CRM (Follow-ups, Contacts, Settings). `pro` and `max` need
  a `paid_through` date; once it passes the shop acts as Free and teammates pause (the owner keeps
  everything). `pro` adds Pipeline, Jobs and Team; `max` gets every module. Every other value
  (`starter`, `shop`, `scale`) is a pilot with every module and no expiry; never map those to Free
  without Frank's reviewed pilot list. The rule lives in `plan_tier()` in the database and
  `src/lib/plans.ts` in the app: change both together. Plans change only through the founder's
  Shops page (`platform_set_plan`). Money totals go through `src/lib/sales.ts` so open estimates
  never count as booked work.
- **Design:** `docs/design-spec.md`, from the July 2026 build. Re-read it before any redesign.

## Ask Frank first

`.frankos.json` holds this repo's guard settings: `main` is a protected branch. It lists nothing
more specific, so the global ask-first rules are the guide.

## Native iPhone app

Open `ios/CabinetShop.xcodeproj`, scheme CabinetShop, iOS 17+. Use Xcode’s default Derived Data or a path under `/tmp` because synced Documents metadata can break simulator signing. Test with the practice shop and the loopback-only Swift check in `ios/Tests/RemoteCheck.swift`. The default sign-in connects to live CabinetShop.io. Never submit test records there.

CabinetShop.io uses App Store Connect app 6852525433, team 287LMVY6W6. Use `ios/TestFlight.plist` for internal-only uploads or `ios/ExternalTestFlight.plist` for external review. Keep practice calls simulated and avoid adding a browser signup link without in-app account deletion. Check the intended build number and testing group in App Store Connect after processing.

Run the expanded iPhone checks with both LOCAL_TEST and PRODUCTION_TEST as shown in ios/Tests/RemoteCheck.swift so the second-session stale estimate check runs too.

Run `python3 -I supabase/checks/concurrent_edits_check.py` locally to verify overlapping saves and keep the original revision through every editor, including Edit Details.
