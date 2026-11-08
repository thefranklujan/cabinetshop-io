---
name: crafted-architecture
description: Load the Crafted & Company stack and architecture reference. Use when working on or reasoning about a Crafted app's tech stack, framework versions, Clerk auth, the Supabase Postgres data store (Drizzle, row-level security, the app role, migrations, embedded-Postgres tests, the Repository and principal pattern), the Airtable internal-operations tier, org/multi-tenant isolation, environment variables, npm dependencies, project/folder structure, the API route pattern, or the server+client page pattern. Trigger on questions like "how do we do auth here", "what's the API route shape", "where do env vars go", or before scaffolding any backend or data-layer code in a Crafted project.
---

Read `architecture.md`. It lives at `.governance/patterns/architecture.md` in an app checkout, `docs/patterns/architecture.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/architecture.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the canonical tech stack and architecture reference for every Crafted & Company website or app: hosting/deploy, core framework versions, Clerk auth flow, the default Postgres data pattern (one Supabase project per production app, a `NOBYPASSRLS` app role and never the service role at runtime, forced RLS per tenant, Drizzle migrations in git, embedded-Postgres policy tests, `Repository<T>` with a principal and `runAs`, modeled on Crafted Homeschool), the Airtable tier (internal operations only, never a system of record, one-way sync from Postgres) and the legacy Airtable pattern for apps not yet moved, styling libraries, required env vars, package.json dependencies, project structure, and the key architectural patterns (page pattern, API route pattern, permission system, navigation).

Do not restate its contents from memory. Open the file so you are working from the current source of truth.
