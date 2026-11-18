# CabinetShop.io

An operating system for custom cabinet shops: clients, quotes, a 13-stage production board,
materials, cut lists, purchase orders, shop-floor time, scheduling, invoices and reporting. Three
surfaces in one Next.js app: the marketing site, the shop app under `/app/*`, and platform admin
under `/platform/*`. `CLAUDE.md` is a symlink to this file.

- **Repo:** thefranklujan/cabinetshop-io
- **Production:** cabinetshop.io (domain per the README; verify in Vercel before any release),
  deployed by Vercel from `main`. **A push to `main` deploys production, so every push to `main`
  waits for Frank.** Work on a branch and open a pull request.
- **Stack:** Next.js 14.2 (App Router), React 18, TypeScript, Supabase Auth (email and password;
  no Clerk), Supabase Postgres with row level security (no Airtable), Resend for outreach email,
  Tailwind 3.4, Lucide, Vercel. Supabase project ref `ibarpcoigmpnicljeyzu`.
- **Tenant isolation:** enforced in the database. Every shop table is gated by RLS:
  `workspace_id in (select current_workspaces())`, where `current_workspaces()` returns the
  caller's workspaces from `workspace_members`. The client never filters by workspace itself; RLS
  is the source of truth. Platform admin is gated by the `is_platform_admin` RPC.
- **Checks before calling work done:** `npm run check` (lint, typecheck, build) and `npm test`
  (vitest). Smoke script in `docs/SMOKE_TEST.md`.
- **Design:** `docs/design-spec.md`, from the July 2026 build. Re-read it before any redesign.

## Ask Frank first

`.frankos.json` holds this repo's guard settings: `main` is a protected branch. It lists nothing
more specific, so the global ask-first rules are the guide.
