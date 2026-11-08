---
name: crafted-design-workflow
description: Load the Crafted & Company design workflow before any visual work. Use when designing or redesigning any user-facing UI for a Crafted project: starting a new site or app, reskinning or restyling an existing one, choosing colors/fonts/layout, building a design-spec, or making visual/aesthetic decisions. Trigger on requests like "design a landing page", "redesign this", "pick a palette/font", "make this look better", or before writing any visual/CSS/component code for a new build. Enforces the Design Brief Questionnaire, design-spec.md, taste parameters, and the anti-slop rules.
---

Read `design-workflow.md`. It lives at `.governance/patterns/design-workflow.md` in an app checkout, `docs/patterns/design-workflow.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/design-workflow.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the canonical design process: the mandatory Design Brief Questionnaire, generating and obeying `design-spec.md`, the design skills stack and the order to invoke it, the design-spec file structure, and the hard design rules (distinctive fonts only, no generic gradients, generous spacing, no slop, accessibility checks, mobile + desktop).

Visual code for a new build or redesign should not start until the design-spec exists. Open the file and follow it.
