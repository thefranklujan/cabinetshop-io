# Pattern: Tech Stack & Architecture

> Canonical reference. Loaded on demand (see `.claude/skills/crafted-architecture`).
> The blueprint (`AGENTS.md`) points here instead of restating this, so there is
> one source of truth. Update this file when the stack changes.

This is the standard stack and architecture for ANY Crafted & Company website or app.

**Amended 2026-11-07 (Frank's decision, Blueprint 6.8.0):** Supabase Postgres through Drizzle, with
row-level security per tenant, is the default data store. Airtable is the internal-operations tier
only. The Airtable pattern below is kept for apps that have not moved yet (Blueprint Part 1).

---

## Hosting & Deployment

| Service | Purpose | Details |
|---------|---------|---------|
| **Vercel** | Hosting & deployment | Auto-deploys on push to `main`. Production builds via `next build`. Serverless functions for API routes. |
| **GitHub** | Source control | Repo pushes trigger Vercel builds automatically. |
| **Vercel Blob** | File/image storage | Used for photo uploads (base64 to blob). `@vercel/blob` package. |

---

## Core Framework

| Technology | Version | Purpose |
|------------|---------|---------|
| **Next.js** | 14.2.5 | App Router, server/client components, API routes, middleware |
| **React** | 18.3.1 | UI rendering |
| **TypeScript** | 5.4.5 | Type safety across the entire codebase |
| **Node.js** | (Vercel runtime) | Serverless API route execution |

---

## Authentication & Multi-Tenancy

| Service | Purpose | Details |
|---------|---------|---------|
| **Clerk** | Auth & org management | `@clerk/nextjs` v5.7.5. Handles sign-in, sign-up, organizations, and role-based access. |
| **Clerk Organizations** | Multi-tenancy | The Clerk `orgId` is the tenant. It becomes the request's principal, and Postgres row-level security plus the repository's own tenant filter isolate each org's rows (Database section). |
| **Clerk Roles** | RBAC | `org:admin`, `org:member` (partner), `org:field`. Mapped to internal roles: `admin`, `partner`, `field`, `new`. |

### Auth Flow
- Middleware (`src/middleware.ts`) uses `clerkMiddleware` to protect all routes except public ones
- Public routes: `/`, `/sign-in`, `/sign-up`, plus any app-specific public pages
- Unauthenticated users get redirected to `/sign-in`
- Org context resolved via `getAuthWithOrg()` from `src/lib/org.ts`

---

## Database / Backend

| Service | Purpose | Details |
|---------|---------|---------|
| **Supabase Postgres** | System of record (default) | One Supabase project per production app. Reached through Drizzle ORM (`drizzle-orm`, `postgres` driver); schema in `src/lib/data/schema.ts`, migrations in `drizzle/` in git. |
| **Airtable** | Internal operations tier only | A base people edit by hand in the grid. Never an app's system of record; see "Airtable tier" below. |

The reference implementation is Crafted Homeschool (`thefranklujan/crafted-homeschool`, `src/lib/data/`,
`drizzle/0001_rls.sql`, `tests/db/`), designed in its
`docs/superpowers/plans/2026-10-31-phase-1a-store-move.md` and cut over by its `docs/runbooks/store-cutover.md`
(PR 24 branch `claude/phase-1b-paper-loop` until it merges). Copy its shape, not its family and student
specifics.

### Postgres pattern (default)

- **One project per production app.** An app's production database is its own Supabase project. Apps that
  share one schema by design (Command PRO v2 with Studio and Home) record that in their `AGENTS.md`.
  Preview and rehearsal databases are separate projects or branches, never the production one. Creating a
  paid project, or one that adds compute cost to the org, is Lane C item 1 (money) unless the brief Frank
  said go to names it and its plan.
- **Two roles, and the service role at runtime never.**
  - The **app role** (`<app>_app`) is the only credential the deployed app holds: `LOGIN`, `NOSUPERUSER`,
    `NOBYPASSRLS`, not the owner of any table, with `SELECT, INSERT, UPDATE, DELETE` granted on the app's
    tables. It is created by a checked-in SQL script (Homeschool: `scripts/sql/roles.sql`) with no password
    in git; the password is set once by the secrets relay and lives only in `DATABASE_URL`.
  - The **admin role** (Supabase's `postgres`) runs migrations and approved imports, from a release step or
    a runbook, through `DATABASE_ADMIN_URL`. It is never in the deployed app's environment.
  - The Supabase **service role key** and the **secret key** are never used by app runtime code. Server code
    that needs Supabase Storage uses a key scoped to storage, read by one module (Homeschool: `src/lib/storage`).
- **The Data API stays closed.** The app reaches Postgres only through Drizzle. Disable the Supabase Data API
  for the project, or expose none of the app's schemas to it, and confirm that `anon` and `authenticated` hold
  no grants on the app's tables (the check is in Homeschool's runbook).
- **Row-level security on every tenant table, forced.** `ENABLE` and `FORCE ROW LEVEL SECURITY` on every table
  that holds tenant data, with policies that read the principal from transaction-local settings and fail
  closed when they are missing. Policies carry no `TO` clause, so they bind every role; only a `BYPASSRLS` role
  (the admin) skips them. A table with no tenant (a global lookup) says so in a comment in its migration.

  ```sql
  CREATE SCHEMA app;
  CREATE FUNCTION app.org_id() RETURNS text LANGUAGE sql STABLE
    AS $$ SELECT nullif(current_setting('app.org_id', true), '') $$;

  ALTER TABLE items ENABLE ROW LEVEL SECURITY;
  ALTER TABLE items FORCE ROW LEVEL SECURITY;
  CREATE POLICY items_tenant ON items
    USING (org_id = app.org_id())
    WITH CHECK (org_id = app.org_id());
  ```

  An app with more than one kind of caller (Homeschool has parent, student, scheduler, grader, agent) sets
  more settings (`app.principal`, `app.user_id`, ...) and writes policies per kind, as `drizzle/0001_rls.sql`
  does. Pre-authentication work (sign-in lookups, where the app runs its own sign-in) gets no table policy
  and no repository fallback. It is an explicit, separately reviewed exception: a narrowly scoped
  `SECURITY DEFINER` function whose owner and the privileges it needs are recorded in its migration (an
  owner holding only those privileges, not the migration admin by default); every object it references
  fully qualified and `SET search_path` fixed to trusted schemas with `pg_temp` last; in the same migration,
  `REVOKE EXECUTE ... FROM PUBLIC` and `GRANT EXECUTE` only to the role that calls it; inputs validated; only
  the fields sign-in needs returned. The policy tests cover calling it from an unauthorized role and an
  attempt to shadow its objects through a writable schema.
- **The principal.** Every database call runs under a principal: who is asking, for which tenant. In a
  request it comes from the session (`getAuthWithOrg()` on the default stack); crons, jobs, webhooks and
  agent connectors set it explicitly with `runAs(principal, fn)` (an `AsyncLocalStorage` scope). No principal
  in scope throws (`NoPrincipalError`); nothing falls back to an unscoped connection.
- **The repository.** `src/lib/data/repository.ts` defines `Repository<T>` (`findById`, `findAll`,
  `findByField`, `create`, `update`, `delete`, `count`); one implementation per table. Each call opens a
  transaction, sets the principal with `set_config(name, value, true)` (transaction-local, so it is safe on
  the transaction pooler), and adds the tenant predicate to every read, update and delete itself, so a foreign
  id matches nothing even before RLS. `create` sets the tenant column from the principal and ignores any
  tenant id in the input. Routes, pages and jobs import repositories from `@/lib/data`; they never build SQL,
  and they never take `orgId` from a request body or query string.
- **The client.** One module-scope Drizzle client per app over the Supabase **transaction pooler**
  (`prepare: false`, a small `max`, short idle and connect timeouts), so each warm serverless instance reuses
  one small pool. A second `postgres()` client anywhere is a defect.
- **Migrations in git.** `drizzle-kit generate` writes SQL to `drizzle/`; RLS policies, helper functions and
  grants are hand-written migrations beside the generated ones. Migrations run with `drizzle-kit migrate` as the
  admin role, inside a reviewed release with a backup (registry Supabase row). No schema change by hand in the
  dashboard; a hotfix made there is back-filled as a migration the same day.
- **Tests on embedded Postgres.** `embedded-postgres` runs a real Postgres in the test process; the suite
  applies every migration, creates the app role, connects as it, and proves the policies: a second tenant reads
  zero of the first tenant's rows and every cross-tenant write is refused or matches nothing. This suite is part
  of `npm test` or a named check in the app's `AGENTS.md`, and it runs in CI. Homeschool:
  `scripts/test-with-embedded-pg.mjs`, `npm run test:db`, `tests/db/rls.test.ts`.

### Airtable tier

- **What it is for.** An internal operations workspace: a base people edit by hand in the grid, where Airtable
  itself is the UI (a project board, a content calendar, an ops tracker).
- **What it is never.** An app's system of record. App code does not write tenant, customer or student data
  to Airtable, and no app reads a value from Airtable that it needs to be correct.
- **When both are needed.** Postgres is the source; Airtable is a one-way copy synced from it (a job or cron
  under its own principal that writes to the base). Nothing syncs from Airtable back into Postgres, and edits
  made in the copy are overwritten by the next sync. If people must edit something the app reads, it is
  operational content: it lives in Postgres behind a Settings UI (Blueprint Part 2).
- **Moving an existing Airtable app.** Not for purity. It moves at its next major phase, or sooner when it hits
  a limit it cannot work around: the per-base API rate limit, no transaction across records, no row-level
  security, or its plan's record cap. Follow Homeschool's order: put the `Repository<T>` seam in front of
  Airtable first, add the Postgres implementation behind the same interface with a `DATA_BACKEND` switch,
  rehearse the import and cutover on a non-production project, then cut over by runbook. The plan gets a Codex
  review; the live import and cutover are Lane C item 5 unless the runbook Frank said go to names them.

### Airtable pattern (legacy, apps not yet moved)

- **Base ID**: Stored in `AIRTABLE_BASE_ID` env var
- **API Key**: Stored in `AIRTABLE_API_KEY` env var
- **Table IDs**: Hardcoded in `src/lib/airtable.ts` as `TABLE_IDS` constant
- **Field Maps**: Each table has a `Record<string, string>` mapping Airtable field names to TypeScript property names
- **Generic CRUD**: `fetchRecords<T>()`, `fetchRecord<T>()`, `createRecord()`, `updateRecord()`, `deleteRecord()` handle all Airtable operations
- **Org isolation**: Airtable has no row-level security, so this contract is the only layer. Every operation requires a nonempty tenant resolved from the authenticated principal, and a missing tenant fails closed. Lists filter by that tenant's `{OrgId}`. Single-record reads (`fetchRecord()`), updates and deletes fetch the stored record and check its `OrgId` before returning data or changing anything; a foreign record is reported as not found. Creates set `OrgId` only from the principal. Updates reject any change to `OrgId` (and any field mapped to it) and accept only explicitly writable fields.
- **Types**: Every table has a corresponding TypeScript interface in `src/types/index.ts`

---

## Styling & UI Libraries

| Technology | Version | Purpose |
|------------|---------|---------|
| **Tailwind CSS** | 3.4.4 | Utility-first styling |
| **clsx** | 2.1.1 | Conditional class merging |
| **tailwind-merge** | 2.3.0 | Deduplicating Tailwind classes |
| **Lucide React** | 0.390.0 | Icon library (all icons sourced from here) |
| **Inter** | (Google Font) | Default app-shell font. NOTE: the Design Workflow bans Inter for new project-level visual design; pick a distinctive font per the project design-spec. |

---

## Additional Services & Integrations

| Service | Package | Purpose |
|---------|---------|---------|
| **Google Maps** | `@react-google-maps/api` | Map views, location tracking |
| **Anthropic (Claude)** | `@anthropic-ai/sdk` | AI assistant features |
| **Web Push** | `web-push` | Browser push notifications |
| **QR Codes** | `qrcode` | Access code QR generation |
| **TanStack Table** | `@tanstack/react-table` | Advanced data table features |
| **date-fns** | `date-fns` | Date formatting and manipulation |

---

## Environment Variables Required

```
DATABASE_URL=               # Runtime: Supabase transaction pooler (port 6543), as the <app>_app role (NOBYPASSRLS)
DATABASE_ADMIN_URL=         # Migrations and approved imports only, as the admin role; never set in the deployed app
NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY=
CLERK_SECRET_KEY=
NEXT_PUBLIC_CLERK_SIGN_IN_URL=/sign-in
NEXT_PUBLIC_CLERK_SIGN_UP_URL=/sign-up
BLOB_READ_WRITE_TOKEN=      # Vercel Blob storage token
ANTHROPIC_API_KEY=          # For AI assistant features (optional)
GOOGLE_MAPS_API_KEY=        # For map features (optional)
VAPID_PUBLIC_KEY=           # Web push notification keys (optional)
VAPID_PRIVATE_KEY=
```

Never set `SUPABASE_SERVICE_ROLE_KEY` (or a Supabase secret key) in the app's runtime environment. Apps
still on Airtable keep `AIRTABLE_API_KEY` and `AIRTABLE_BASE_ID` until they move.

---

## NPM Dependencies (package.json)

```json
{
  "dependencies": {
    "@clerk/nextjs": "^5.7.5",
    "@vercel/blob": "^2.3.1",
    "clsx": "^2.1.1",
    "date-fns": "^3.6.0",
    "drizzle-orm": "^0.45.4",
    "lucide-react": "^0.390.0",
    "next": "14.2.5",
    "postgres": "^3.4.9",
    "react": "^18.3.1",
    "react-dom": "^18.3.1",
    "tailwind-merge": "^2.3.0",
    "zod": "^3.23.8"
  },
  "devDependencies": {
    "@types/node": "^20.14.0",
    "@types/react": "^18.3.3",
    "@types/react-dom": "^18.3.0",
    "autoprefixer": "^10.4.19",
    "drizzle-kit": "^0.31.11",
    "embedded-postgres": "^17.11.0-beta.19",
    "postcss": "^8.4.38",
    "tailwindcss": "^3.4.4",
    "typescript": "^5.4.5"
  }
}
```

Add additional packages as needed per project (e.g., `@anthropic-ai/sdk`, `@react-google-maps/api`, `web-push`, `qrcode`).

---

## Project Structure

```
src/
  app/
    app/                    # Authenticated app pages (URL: /app/*)
      dashboard/
      [feature]/
        page.tsx            # Server component (auth + data fetch)
        FeatureClient.tsx   # Client component (interactivity)
      layout.tsx            # App shell with sidebar + main content
      error.tsx             # Error boundary
    api/                    # API routes (serverless functions)
      [feature]/route.ts    # GET, POST, PATCH, DELETE handlers
    sign-in/
    sign-up/
    layout.tsx              # Root layout (Clerk provider, fonts)
    page.tsx                # Landing page
  components/
    layout/                 # Sidebar, Header, SidebarProvider, MainContent
    ui/                     # Modal, Toast, DetailPanel, etc.
    DataTable.tsx           # Generic data table component
  lib/
    data/
      repository.ts         # Repository<T> interface
      context.ts            # Principal, runAs, currentPrincipal
      client.ts             # The one Drizzle client (transaction pooler, app role)
      schema.ts             # Drizzle schema
      <table>.ts            # One repository per table: transaction, set_config, tenant filter
      index.ts              # What routes and pages import
    airtable.ts             # Legacy only: Airtable CRUD for apps not yet moved
    permissions.ts          # Role definitions, nav items, access control
    org.ts                  # Clerk org/auth resolution
    access-control.ts       # Column visibility & field-level permissions
  types/
    index.ts                # All TypeScript interfaces & types
drizzle/                    # Migrations in git: generated schema SQL plus hand-written RLS, helpers, grants
scripts/sql/roles.sql       # Creates the <app>_app role (no password in git)
tests/db/                   # Embedded-Postgres tests of the policies
```

---

## Key Architectural Patterns

### 1. Page Pattern (Server + Client Components)
Every page follows this pattern:
```
page.tsx (Server Component)
  - Authenticates via getAuthWithOrg()
  - Checks role permissions via canAccessTable()
  - Reads through the repositories in @/lib/data (scoped by the session's principal)
  - Passes data as props to client component

FeatureClient.tsx (Client Component)
  - Receives server-fetched data as props
  - Handles all interactivity (filters, sorting, CRUD)
  - Calls API routes for mutations (POST, PATCH, DELETE)
  - Auto-refreshes data after mutations
```

### 2. API Route Pattern
```typescript
export const dynamic = "force-dynamic";
import { NextRequest, NextResponse } from "next/server";
import { z } from "zod";
import { getAuthWithOrg } from "@/lib/org";
import { canAccessTable, clerkRoleToInternal } from "@/lib/permissions";
import { items, NoPrincipalError, NotFoundError } from "@/lib/data";

// Only the fields a client may set. The tenant (org_id), ids, timestamps and any
// server-managed column are absent, and .strict() rejects anything not listed.
const CreateItem = z.object({ name: z.string().min(1), notes: z.string().optional() }).strict();
const UpdateItem = CreateItem.partial().strict();

// Role check per handler. The repository and RLS scope the tenant; they do not check roles.
async function guard(mode: "read" | "write") {
  const { userId, orgId, orgRole } = await getAuthWithOrg();
  if (!userId || !orgId) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  if (!canAccessTable(clerkRoleToInternal(orgRole), "items", mode)) {
    return NextResponse.json({ error: "Forbidden" }, { status: 403 });
  }
  return null;
}

function fail(error: unknown, message: string) {
  if (error instanceof z.ZodError) return NextResponse.json({ error: "Invalid input" }, { status: 400 });
  if (error instanceof NoPrincipalError) return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  if (error instanceof NotFoundError) return NextResponse.json({ error: "Not found" }, { status: 404 });
  return NextResponse.json({ error: message }, { status: 500 });
}

export async function GET() {
  const denied = await guard("read");
  if (denied) return denied;
  try {
    return NextResponse.json({ data: await items().findAll() });
  } catch (error) {
    return fail(error, "Failed to fetch");
  }
}

export async function POST(request: NextRequest) {
  const denied = await guard("write");
  if (denied) return denied;
  try {
    const input = CreateItem.parse(await request.json());
    const created = await items().create(input); // the repository sets org_id from the principal
    return NextResponse.json({ data: { id: created.id }, success: true }, { status: 201 });
  } catch (error) {
    return fail(error, "Failed to create");
  }
}

export async function PATCH(request: NextRequest) {
  const denied = await guard("write");
  if (denied) return denied;
  try {
    const { id, ...rest } = await request.json();
    if (typeof id !== "string" || !id) return NextResponse.json({ error: "Missing id" }, { status: 400 });
    await items().update(id, UpdateItem.parse(rest)); // another org's id matches no row: NotFoundError
    return NextResponse.json({ success: true });
  } catch (error) {
    return fail(error, "Failed to update");
  }
}

export async function DELETE(request: NextRequest) {
  const denied = await guard("write");
  if (denied) return denied;
  try {
    const id = new URL(request.url).searchParams.get("id");
    if (!id) return NextResponse.json({ error: "Missing id" }, { status: 400 });
    await items().delete(id);
    return NextResponse.json({ success: true });
  } catch (error) {
    return fail(error, "Failed to delete");
  }
}
```

Three checks, each independent of the others: the role check in the route (`canAccessTable()`), the
input schema that allows only client-editable fields, and the tenant scope in the repository and the
RLS policy. Removing one never relies on another to cover it.

### 3. Permission System
- 4 roles: `admin` (full access), `partner` (most access, no financial KPIs), `field` (limited), `new` (no access)
- `ROLE_PERMISSIONS` object defines which tables each role can read/write
- `NAV_ITEMS` array defines sidebar navigation with role-based visibility
- Field-level hiding via `hiddenFields` per role
- Column-level visibility per user via `access-control.ts`

### 4. Navigation Structure
- Defined in `permissions.ts` as `NAV_ITEMS` array
- Supports nested children (collapsible groups)
- Each item: `{ label, href, icon, roles, children?, isButton? }`
- All hrefs use `/app/` prefix
- Sidebar renders dynamically based on user's role
- Drag-to-reorder support in sidebar
