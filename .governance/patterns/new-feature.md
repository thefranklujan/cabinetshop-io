# Pattern: Build & Dev Commands + Adding a Feature

> Canonical reference. Loaded on demand (see `.claude/skills/crafted-new-feature`).
> Pairs with `architecture.md`. Update here, not in the blueprint.

---

## Build & Dev Commands

```bash
npm run dev          # Start dev server (port 3000)
npm run build        # Production build (next build)
npm run start        # Start production server
npm run lint         # Run ESLint
npx vercel --prod    # Manual deploy to Vercel production (Frank-only; see registry)
```

---

## How to Add a New Feature (Step-by-Step)

Default stack (Postgres, `architecture.md` "Postgres pattern"):

1. **Add the table** to the Drizzle schema with its tenant column (`org_id`), then `npm run db:generate`
2. **Write the policy migration**: `ENABLE` and `FORCE ROW LEVEL SECURITY` and the tenant policy, beside the generated SQL in `drizzle/`; grant the app role its privileges
3. **Add the repository** for the table in `src/lib/data/` (transaction, principal settings, tenant filter on every call) and export it from `@/lib/data`
4. **Add the policy test** in `tests/db/`: a second tenant reads none of the first's rows and cannot write them
5. **Add permissions** in `src/lib/permissions.ts` (role tables, nav item)
6. **Add icon** to Sidebar.tsx `ICON_MAP` if using a new icon
7. **Create API route** at `src/app/api/{feature}/route.ts` (see API Route Pattern in `architecture.md`)
8. **Create page** at `src/app/app/{feature}/page.tsx` (server) + `Client.tsx` (client)
9. **Build, commit, push.** The migration ships inside the release (Supabase row in `tool-capability-registry.md`). Production activation follows the app's deploy recipe and the Vercel deploys row in `tool-capability-registry.md` (Frank-only); a push is not an approval

Apps not yet moved off Airtable replace steps 1 to 4 with: create the table (Meta API or Airtable UI;
schema changes on a live base follow the Airtable row in the registry and `.frankos.json`), add its type
in `src/types/index.ts`, its field map, CRUD functions and `TABLE_IDS` entry in `src/lib/airtable.ts`,
implementing the full org isolation contract in `architecture.md` ("Airtable pattern (legacy)"): lists,
single-record reads, creates, updates and deletes, with `OrgId` never writable by an update. A new table is a good moment to ask whether
the app has reached the point where it moves (Blueprint Part 1, "Existing Airtable apps").

---

## Operational changes are DB-backed, not code

Editable lists (stages, types, categories), AI prompts, email templates, brand
bits, and default values must be database-backed and manageable from a Settings
UI, never hardcoded. Triggering a redeploy for a content tweak is a failure mode.
Pattern: table → API → Settings UI → consumers read from DB.
