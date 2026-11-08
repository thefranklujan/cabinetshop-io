---
name: crafted-new-app
description: Load the Crafted & Company new-app checklist. Use when Frank wants to start a new app, product, site, or tool: scaffolding a project, creating its folder and GitHub repo, copying the template, writing its AGENTS.md and .frankos.json, syncing governance into it, or linking Vercel. Trigger on requests like "start a new app", "scaffold X", "create a repo for Y", "new project under Crafted Systems", or before the first commit of any new codebase.
---

Read `new-app.md`. It lives at `.governance/patterns/new-app.md` in an app checkout, `docs/patterns/new-app.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/new-app.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the canonical order of operations for a new Crafted & Company app: Frank's decisions, Codex-led requirements and design spec, scaffold from the template, `scripts/sync-governance.sh --init`, own GitHub repo, Vercel link, the database (a Supabase project with an `NOBYPASSRLS` app role, forced RLS and the embedded-Postgres policy test; a paid project stays Lane C money unless the brief names it), and the checklist that must be green before feature work. Also read `frankos-profile.md` beside it for the guard profile the new app starts with.

Do not restate its contents from memory. Open the file so you are working from the current source of truth.
