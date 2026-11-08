---
name: crafted-new-feature
description: Load the Crafted & Company feature-build checklist and dev/deploy commands. Use when adding a new feature, page, table, or API route to a Crafted app, or when you need the build/dev/lint/deploy commands. Trigger on requests like "add a feature for X", "create a new page/table", "wire up CRUD for Y", or "how do I deploy this". Also covers the rule that operational content (lists, prompts, templates, defaults) must be DB-backed and editable from Settings, not hardcoded.
---

Read `new-feature.md`. It lives at `.governance/patterns/new-feature.md` in an app checkout, `docs/patterns/new-feature.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/new-feature.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the canonical step-by-step for adding a feature to a Crafted & Company app (Drizzle table → RLS policy migration → repository → policy test → permissions → icon → API route → page → deploy, with the legacy Airtable steps for apps not yet moved), the build/dev/deploy command list, and the DB-backed-operational-changes rule.

For the API route and page code patterns referenced in step 7-8, also load `crafted-architecture`. Open the file rather than working from memory.
