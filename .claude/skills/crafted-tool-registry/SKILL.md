---
name: crafted-tool-registry
description: Load the Crafted & Company Tool Capability Registry. Use at session intake and before using any MCP connector, plugin, or Claude Code tool that could read or mutate a live system — Chrome MCP against Command PRO, Vercel logs/deploys, GitHub, Supabase, Airtable, Stripe, QuickBooks, Kajabi, code-review, memory, instruction-file edits, or scheduled agents/hooks. Trigger on questions like "can I touch this", "is this tool read-only", "do I need approval to deploy/migrate/write", or before any tool action whose blast radius reaches production, billing, customer data, or governance files.
---

Read `tool-capability-registry.md`. It lives at `.governance/patterns/tool-capability-registry.md` in an app checkout, `docs/patterns/tool-capability-registry.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/tool-capability-registry.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the canonical source of truth for which tools a session may use, in what mode
(read-only / write-gated / prohibited), with what approval (none / per-action / Frank-only),
when each was last verified, the proof behind it, its failure modes, and what it must never do.

Governing principle: tools are the means, FrankOS is the governor. Reach never loosens a
mutation gate; when a tool and a locked rule disagree, the rule wins.

Do not restate its contents from memory. Open the file so you are working from the current
source of truth, and re-verify any row whose `last_verified` date is stale before trusting it.

For dispatching OpenAI Codex as a worker, also read `docs/patterns/codex-worker.md`.
