# Pattern: FrankOS Profile

> Canonical reference for the per-app guard profile. Loaded on demand. Update here, not in
> the blueprint. The tool registry (`tool-capability-registry.md`) governs tools and
> connectors; FrankOS governs what an agent may do inside one app repo. When they disagree,
> the stricter rule wins.

**Version:** 1.0.0 (2026-10-31)

## What it is

FrankOS is the governor. Every app repo carries a machine-readable approval policy in
`.frankos.json` at its root. Agents read it at intake and obey it for the whole session.
An optional `docs/frankos.md` explains the classification in plain language; it never
restates the lists, which live only in the JSON.

The baseline for a new app is `templates/frankos.base.json` in the spine, written by
`scripts/sync-governance.sh --init`. Existing profiles: Crafted Homeschool
(`guarded-kids-ai-learning-app`), Crafted Finance Ledger (`guarded-finance`), MatFlow and
CabinetShop.io (open).

## Schema

| Field | Meaning |
|-------|---------|
| `name` | Package slug of the app |
| `classification` | `open`, or `guarded-<domain>` when the repo touches real customer, student, financial or health data |
| `allow_commit` | Local commits permitted after review |
| `allow_pre_review_commit` | Commits before a review pass; default `false` |
| `allow_push` | Push to `push_remote/push_branch` without asking; `false` means every push waits for Frank |
| `push_remote`, `push_branch` | Where approved pushes go |
| `protected_branches` | Never force-pushed, rebased, or deleted |
| `guard.forbidden_commands` | Never run by an agent, approval or not. Frank runs them himself |
| `guard.approval_required_actions` | Each waits for Frank's explicit yes, per action |
| `guard.required_checks` | Commands that must pass before a commit is offered |
| `guard.protected_paths` | Never printed, edited, or committed without approval |
| `guard.<data flags>` | Free-form booleans such as `real_student_data` or `sample_data_only` that name why the repo is guarded |

## Rules

- **Inherit, then tighten.** A profile may add restrictions to the spine's rules. It may not
  loosen one. An exception needs Frank's recorded approval in the app's `AGENTS.md`.
- **New apps start closed.** `allow_push` is `false` until Frank flips it. Cloud sessions
  therefore work on branches and open pull requests; Frank merges.
- **Checks are the gate.** `required_checks` run before any commit is proposed. A red check
  stops the work, it does not get committed "to fix later".
- **No silent reclassification.** Changing `classification`, `allow_push`, or anything under
  `guard` is itself an approval-required action.
- **Stale profile docs are a defect.** When `docs/frankos.md` says something the repo
  contradicts (a check that now exists, a file that is now tracked), fix the doc in the same
  change.
