# Pattern: Starting a New App

> Canonical reference. Loaded on demand (see `.claude/skills/crafted-new-app`). Update here,
> not in the blueprint. Every step below is done from a Claude Code session opened in the
> spine; the app gets its own repo, remote, and governance copy before any feature code.

**Version:** 1.1.0 (2026-11-07): Postgres is the default store (Blueprint 6.8.0); step 5 adds the database. Previous: 1.0.0 (2026-10-31).

## 0. Decide (Frank)

Name, brand folder (Crafted Kitchens / Crafted Systems / Internal Tools / ...), one-line
pitch, primary user, core action, monetization, stack (default: Part 1 of the blueprint;
native or other stacks are allowed and the app's `AGENTS.md` records the choice), and the
guard classification (`open` or `guarded-<domain>`, see `frankos-profile.md`).

## 1. Requirements and design direction (Codex leads, Part 3)

Codex writes the requirements and architecture brief and sets the design direction in
`design-spec.md` through the Design Brief Questionnaire (`design-workflow.md`). Claude
challenges it, then writes the implementation plan; Codex adversarial-reviews the plan.
No UI code before the spec is signed off (Part 2).

## 2. Scaffold

Folder convention (decided 2026-10-03, `Master Plan/COMPUTER-ORGANIZATION-AUDIT-AND-PLAN-2026-10-03.md`):
code lives only in `~/Crafted & Company/Code/<repo-name>/`, one clone per repo, folder name equal
to the GitHub repo name, beside the Spine. The product's documents and assets go in
`~/Crafted & Company/Brands/Crafted Systems/Projects/<Product>/` (or the owning brand's folder),
never in the repo. Older nested copies under the Spine's own `Crafted & Company/` folder are the
pre-October layout and are being frozen; do not create new ones.

Default web stack: copy `Archive Desk/_template`, then run its `setup.sh "<Product>"` (renames
the package, `git init`, `npm install`, `.env.local` from `.env.example`). The template's data
layer still ships the legacy `src/lib/airtable.ts`; until the template carries the Postgres
layer, replace it with the `src/lib/data/` shape from Crafted Homeschool (`architecture.md`,
"Postgres pattern") before the first feature. Other stacks: use the framework's generator,
then continue with step 3.

## 3. Governance

```bash
scripts/sync-governance.sh "$HOME/Crafted & Company/Code/<repo-name>" --init "<Product>"
```

That writes `AGENTS.md` (loader), `CLAUDE.md` symlink, `.governance/` (pinned blueprint and
patterns), `.claude/skills/crafted-*`, and a baseline `.frankos.json`. Fill in section 2 of
`AGENTS.md` (repo, production, stack, checks) and set the `.frankos.json` classification.
Commit these as the app's first commit.

## 4. Repository

```bash
gh repo create thefranklujan/<slug> --private --source . --push
```

The first push of a brand-new repo is allowed: nothing is in production. After that,
`.frankos.json` governs (`allow_push` is `false` by default, so pushes wait for Frank).

## 5. Hosting and secrets

`vercel link`, then `vercel env pull .env.local`. Production env vars are set in the Vercel
dashboard by Frank (registry: Frank-only). Never commit `.env*` except `.env.example`.

Database (default stack, `architecture.md` "Postgres pattern"): one Supabase project for
production, plus a separate one or a branch for previews. A paid project, or one that adds
compute cost to the org, is Lane C item 1 unless the brief names it and its plan. Then: the
`<app>_app` role from `scripts/sql/roles.sql` (`NOBYPASSRLS`, password by the secrets relay),
the first migration with RLS enabled and forced on every tenant table, the Data API disabled,
`DATABASE_URL` (transaction pooler, app role) in Vercel, `DATABASE_ADMIN_URL` only where
migrations run, and the embedded-Postgres policy test in CI. Airtable is never the store of a
new app; an internal-operations base beside it is fine (Blueprint Part 1, "Airtable tier").

## 6. Build and ship

Part 2 invariants apply: DB-backed operational content, spec-driven design, mobile and
desktop with zero console errors. Codex reviews the pull request before Frank merges.
Record the app in memory (project file) and, once live, add its production URL and deploy
recipe to `AGENTS.md` section 2.

## Checklist

- [ ] Frank's decisions recorded (step 0)
- [ ] `design-spec.md` signed off
- [ ] own repo and remote; first commit contains `AGENTS.md`, `CLAUDE.md`, `.governance/`, `.frankos.json`
- [ ] `scripts/sync-governance.sh <app> --check` passes
- [ ] Vercel linked, env pulled, `npm run build` green
- [ ] Supabase project, app role (`NOBYPASSRLS`), forced RLS migration, Data API off, and the embedded-Postgres policy test green in CI
