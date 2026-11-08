# Pattern: Working with Codex

> Canonical reference for the Claude Code / Codex handoff. The role split itself
> lives in `AGENTS.md` Part 3 with the decision lanes; this doc holds the mechanics.
> Updated 2026-10-31.

## Channels

**Primary: the official OpenAI plugin** `codex@openai-codex` (github.com/openai/codex-plugin-cc,
Apache-2.0), installed at user scope on 2026-10-30. Requires `codex` on PATH
(npm `@openai/codex`, currently `/opt/homebrew/bin/codex`) signed in with
Frank's ChatGPT account. Codex reads `~/.codex/AGENTS.md` (installed by
`scripts/setup-machine.sh` from `global/CLAUDE.md`) and the opened folder's `AGENTS.md`
before every pass, so role rules carry over; in an app repo that is the loader plus
`.governance/AGENTS.md`.

| Command | Use for | Notes |
|---------|---------|-------|
| `/codex:review [--wait\|--background] [--base <ref>] [--scope auto\|working-tree\|branch]` | Native read-only review of local git state | Returns Codex output verbatim; never fixes |
| `/codex:adversarial-review` | Steerable challenge review of a plan or diff; security framing goes here | The "plan approval" and "security review" rows in Part 3 |
| `/codex:rescue` | Hand a stuck task, diagnosis, or substantial parallel chunk to Codex | Also available as the `codex:codex-rescue` subagent |
| `/codex:status`, `/codex:cancel`, `/codex:result`, `/codex:transfer` | Track, stop, fetch, or move a running Codex job | |
| `/codex:setup [--enable-review-gate\|--disable-review-gate]` | Readiness check; toggle the stop-time review gate | Gate policy is per project (Part 3) |

Sessions started before the plugin was installed do not see the slash commands.
Drive the same runtime directly:

```bash
node ~/.claude/plugins/cache/openai-codex/codex/<version>/scripts/codex-companion.mjs review "--wait --base <ref> --scope branch"
```

**Secondary: the worker lane** (`codex-worker` script, worktree-per-task,
branch `codex/<name>`, sandboxed `codex exec`, network off by default). It
dispatches an isolated parallel chunk when the plugin's rescue is too coupled to
the current session. Installed on this Mac: `~/.local/bin/codex-worker` and the
`~/.local/bin/codex` shim (verified 2026-10-31; an earlier note saying otherwise was wrong).
The worker prepends a guardrail block to every brief that reports the selected sandbox
and the requested command-network setting separately, requires a connectivity probe
before relying on it, rejects `--read-only --net` (the network setting applies only to
the workspace-write sandbox), and limits the network to reads by authorization, not by
mechanism.

```bash
codex-worker run  [-r REPO] [-b BASE] [-n NAME] [-m MODEL] [--read-only] [--net] "brief"
codex-worker resume NAME "follow-up brief"
codex-worker review [-r REPO]
codex-worker list | diff NAME | clean NAME [--force]
```

> Canonical source: `tools/codex-worker` in the Spine (installed copy `~/.local/bin/codex-worker`). 2026-11-02: `resume` was broken against the current Codex CLI (`codex exec resume` rejects `-C`); fixed by running Codex from inside the worktree. Live resume test pending the next real resume; until then prefer a fresh `run` with a new name and the previous artifacts staged as inputs.


## Invariants (do not weaken)

- Codex never commits, pushes, deploys, or writes to a live system. Merging a
  Codex branch or applying its diff is Claude's action under the normal git
  workflow, after Claude has read the diff.
- Codex review output is returned verbatim. Claude does not paraphrase it or
  quietly fix what it flagged; fixing is a separate, visible step.
- Sandboxed runs default to network off. `--net` requests command network for
  read-type tasks in the workspace-write sandbox; reads-only is an authorization rule,
  connectivity is verified by a probe, and the flag never widens the write sandbox.
- Codex runs on Frank's ChatGPT plan, not the Claude session's budget.
- Every brief carries the standing guardrails: stay in scope, report instead of
  fixing outside the brief, end with what was done / how it was verified / what
  is left.

## When Codex gets work (Claude decides per task; Frank can override)

1. **Plan or PR review.** Always, before building from a plan and before
   merging. Cheapest, highest-value use.
2. **Lane B approval.** Any decision Part 3 puts in Lane B (scope, architecture,
   design direction, security-sensitive change, production release, governance
   edit) goes to `/codex:adversarial-review` with the proposal and the evidence.
   Codex's verdict is the approval; Frank is told in the closing report, not
   asked. Codex output is saved verbatim under `work/reviews/` with Claude's
   disposition of each point. A release also needs Codex's blind test of the
   preview (row "Test" in Part 3), or, for a governance-only diff, the six items of the
   Part 3 exception.
3. **Unanchored second opinion.** Eyes that did not watch the change being
   written, including security framing.
4. **Rescue.** Claude has failed twice at the same fix, or needs a deeper
   root-cause pass.
5. **Parallel chunk.** Independent files, big enough that running alongside
   saves wall-clock time (tests, a migration, a data script).
6. **Frank asks** ("give this to Codex", "each of you audit X independently").

Never give it: deploys or live-system writes; a handful of edits; work that
depends on what the current session already knows.

## Loop limits

Convergence loops (Claude drafts, Codex critiques, repeat) cap at **three
rounds**. After round three Claude stops and hands Frank both positions with
the specific points of disagreement (Part 3, Lane C item 8). No loop runs
unbounded. If Codex cannot be reached, a Lane B item waits or goes to Frank;
Claude never approves its own Lane B proposal.

## Independent-audit pattern

Codex leads an audit (Part 3): it selects the evidence it needs, evaluates, and writes
the report. Claude collects only what Codex cannot reach (live systems through the
connectors, the browser, logs) and returns raw results with the query, scope, timestamp
and stated omissions, never conclusions. Codex may name follow-up queries; Claude runs
them verbatim. Where Claude has also audited with its own tools, it sends its findings
for one rebuttal round, then writes the joint conclusion naming where the two agreed,
disagreed, and why. Both raw reports are saved verbatim under `work/reviews/` and linked
from the conclusion, so the builder never filters the evaluator's evidence.

## Writing a brief

State the goal, the files or area, what done looks like, and how to verify.
Codex has none of the session's context, so synthesize; never write "as
discussed". One brief, one deliverable.

## Packets: what Claude hands Codex before Codex authors

Codex authors the acceptance contract, consequential architecture and the design spec
(Part 3). It starts cold, so the dispatch carries everything it cannot reach, verbatim and
with provenance. Packets are saved under `work/packets/<date>-<topic>/` and linked from the
review record.

**Inputs packet** (requirements, architecture):

- Frank's words on the topic, quoted verbatim with date and channel; never paraphrased.
- Locked decisions and standing directions from memory that touch the topic, each with
  its memory file name and date.
- Live-system facts as raw results: the query or connector call, its scope, the timestamp,
  the unedited output, and a list of what was not queried.
- Target repository and revision; the governing contracts of that project
  (`.frankos.json`, `.governance/`, approved stack, registry rows that apply).
- Affected users and roles, and their permission boundaries.
- Current behavior of the area in scope, and representative workflows and data,
  including extremes (empty, large, malformed).
- Intended outcome in Frank's terms; exclusions; dependencies; measurable constraints
  (performance, cost, budget, deadlines).
- Open questions Claude already knows about, marked as open.

Every field is present; a field Claude cannot fill says "unknown" or "not applicable"
rather than being left out. Codex's contract ties each acceptance criterion to evidence in
the packet or to a named assumption, and names every requirement it could not verify.
Claude's challenge is written, saved in the record, and answers each unverified item.

**Readiness rule.** An unresolved question that touches scope, permissions, preservation
or observable success blocks approval of the affected work. Each blocker gets an owner and
a resolution route (a query Claude runs, a memory file, a Codex pass); only Lane C items go
to Frank. Codex records the Lane B decision on its own contract only after Claude's
challenge has passed; that record is not independent review of the contract, and the
record says so.

**Design packet** (UI/UX): the approved acceptance contract and its inputs packet, plus
user roles and primary journeys; route and navigation structure; representative content
and data extremes; existing component behavior or a recorded walkthrough; available
assets and fonts; target platforms and viewports; accessibility requirements; the
design-system tokens and README exported to files in the repo
(`docs/design-systems/<name>/`); screenshots of the current state at phone (375px) and
desktop width for every screen in scope (marked "new build, no current state" where there
is none); and the brand constraints. Codex returns `design-spec.md`, the task flows and acceptance criteria, and
the **capture list**: the flows, viewports and states (loading, empty, validation, error,
keyboard focus) that the post-build evaluation must cover. After build, Claude records
the whole list without selecting; Codex evaluates against the spec, with its own browser
where it works.

## Reciprocal review

Codex reviews Claude's code before merge; Claude reviews and tests every Codex-authored
chunk (worker lane or rescue) before merge, and the record names author and reviewer per
artifact. A Codex Lane B signoff on a release that contains a Codex chunk is valid only
with Claude's recorded review of that chunk.

## Blind acceptance test of a preview (release gate)

1. Claude dispatches a **fresh** Codex thread (`task`, never `--resume-last`) with: the
   immutable preview URL or deployment id, the approved acceptance criteria, test
   accounts and fixtures, permitted actions, and nothing of the builder's walkthrough,
   expectations or results.
2. Codex checks browser availability, access, and separation from production data. A
   configured plugin is not a passing check; an observed interaction is.
3. Codex runs the journeys at phone and desktop width, records failures and coverage
   gaps, gathers screenshots and any console or network evidence, and returns the
   deployment identity it tested.
4. Claude saves the output verbatim in the rollout record. HTTP checks from the sandbox
   (reachable with `--net`; verified 2026-10-31) are not an acceptance test.
5. If the Codex test cannot run, the release holds and the record says why, unless the
   governance-only exception in Part 3 applies and the record shows its six items. A fresh
   Claude subagent may add supplementary coverage; it is never the gate.

**Status 2026-10-31, proven unattended (Claude, due 2026-11-07, met).** A fresh Codex thread
dispatched through the worker lane ran the full probe (load, navigate one link, fill one
field without submitting, screenshot, report at 375px and 1280px) against a live Vercel
preview with no human present. Exact command, run from a directory holding the brief:

```bash
codex-worker run -r "/Users/franklujan/Crafted & Company/Code/CraftedAndCo" --net -n <name> - < brief.md
```

The brief must say: skip the AGENTS.md intake; use the node and playwright-core bundled in
ChatGPT.app (`/Applications/ChatGPT.app/Contents/Resources/cua_node/bin/node`,
`.../cua_node/lib/node_modules/playwright-core/index.mjs`); launch the Playwright headless
shell at `~/Library/Caches/ms-playwright/chromium_headless_shell-1234/chrome-headless-shell-mac-arm64/chrome-headless-shell`
with `args: ["--single-process", "--no-zygote", "--disable-gpu"]` and keep one browser
context, switching widths with `page.setViewportSize()`; then the share URL and the criteria.
Nothing must be running on the Mac. Alternative with the same brief shape: the dispatcher
starts a headless Google Chrome outside the sandbox with `--remote-debugging-port=9222`
and Codex uses `chromium.connectOverCDP("http://127.0.0.1:9222")`; also proven. Before
dispatch, Claude mints access to the protected preview with the Vercel MCP tool
`get_access_to_vercel_url` (share link, 23 h) because `frank-lujan` and `craftedsystems-site`
previews sit behind Vercel SSO. What it cannot do: start a normal multi-process Chromium
inside the seatbelt (mach bootstrap check-in is denied), sign in as a Vercel member, see a
visible browser or system dialogs, or stand in for a real device. Paths that do not work
unattended: the Codex browser plugin (its access host is injected only into the desktop
app's own processes) and the `computer-use` MCP server (per-app approval by elicitation that
nobody can answer). Full record, verbatim outputs, scripts and screenshots:
`work/reviews/2026-10-31-codex-blind-test-proof.md`. The Codex app session Frank opens stays
the fallback when a visible browser or a signed-in session is required.