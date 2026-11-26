# CabinetShop.io security repair, release 1: executable implementation plan

Round 3, revised 2026-11-08 after Codex plan review round 2; supersedes sha256 eaaab3466423e49d10d288cf490e89dcf9594bddd569cd2f726a5c8aa57ede51.

**Gate:** Blueprint Part 3 "Plan approval" (Claude writes the executable plan; Codex adversarial review; nothing is built from an unreviewed plan).
**Status:** round 3 draft for Codex plan review, the last round before any unresolved disagreement goes to Frank with both positions. Not approved. Nothing in this file has been executed.
**Date:** 2026-11-08. **Author:** Claude (session 72c138f1 dispatch, plan subagent).
**Plan reviews:** `SPINE/work/reviews/2026-11-08-cabinetshop-security-repair-plan-review.md`: round 1 (REJECT of sha256 `aec95037d2ba0061e268d29f0295f4599d5705410f34a80bdf0da98e31f6a997`; findings PR-1 to PR-15; rulings RQ-1 to RQ-5; coverage-gap table) and round 2 (REJECT of sha256 `eaaab3466423e49d10d288cf490e89dcf9594bddd569cd2f726a5c8aa57ede51`; disposition table for PR-1 to PR-15, new findings PR2-16 to PR2-26, rulings (a) to (d)). Every round 2 item is resolved in the sections named in `APP/docs/superpowers/plans/2026-11-08-security-repair-release-1-plan-r3-changelog.md`; the round 2 change log (`...-plan-r2-changelog.md`) stays beside it for round 1. The change logs are navigation aids; this file is binding.

Abbreviations used throughout:

- **SPINE** = `/Users/franklujan/Crafted & Company/Code/CraftedAndCo`
- **APP** = `/Users/franklujan/Crafted & Company/Code/cabinetshop-io`
- **CONTRACT** = `SPINE/work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2.md`
- **DECISION** = `SPINE/work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2-codex-decision.md`
- **PACKET** = `SPINE/work/packets/2026-11-08-cabinetshop-security-repair/` (`live/` = its `03-live-facts/`)
- **EV** = `SPINE/work/reviews/assets/2026-11-08-cabinetshop-security-r1/` (evidence folder created in phase 1)
- **PROD** = Supabase project `ibarpcoigmpnicljeyzu` (Postgres 17.6.1.104, org `iliringoowyiowdngkuy`)
- **BR** = the single disposable Supabase branch of PROD authorized by Frank's price line (its ref is written `<BRANCH_REF>`; its branch id `<BRANCH_ID>`)
- **SB** = `/Users/franklujan/.local/bin/supabase` (CLI 2.113.0, logged in, no project linked)
- **RUN** = the run id `r1-<yyyymmddHHMM>` (UTC) of one fixture generation. RUN0 is fixed in phase 3d step 0, before any transformation of the branch, and covers S0 to S2 (no identity is created under it). A new RUN is fixed at the start of every fixture generation and after every branch reset: RUN1 (upgrade rehearsal, S4 to S9), RUN2 (the pre-apply fixture world of S10), RUN3 and RUN4 (the per-run consumable fixtures of blind runs 1 and 2, created under maintenance mode by the transitions T23 and R-BLIND), RUNCB (clean bootstrap, S12). Every synthetic address and allowlist row names the RUN in force when it is created; `EV/phase08/runs.md` lists the RUNs in force at every moment.
- **LIFE** = one environment life of BR, from creation or from a `reset_branch` (or the 10B teardown) to the next reset: LIFE-1 (creation to the S2 reset), LIFE-2 (S2 reset to the S10 reset), LIFE-3 (S10 reset to the 10B teardown), LIFE-CB (10B). The two real seed rows are removed exactly once per LIFE (0.8, SEED-REMOVE); every later check asserts zero (SEED-ZERO).
- **INV** = the shared membership-invariant assertion block (phase 6a, I1 to I10), inlined byte-identically in every precondition and postcondition block of the forward, inverse and recovery artifacts.
- **CANON(m)** = the single canonical membership-row serialization (phase 7.3), rendered into every binding, detector and report query from one fragment.
- **F-RO** = the production read-only call form proven on BR first, including branch-proven cleanup after errors and cancellations (phase 7.0): F-RO-T or F-RO-D.
- **CDCE** = the Codex-directed, Claude-executed acceptance procedure (phase 10): Codex authors the cases, scripts and expected outcomes from the contract alone; Claude runs them verbatim and returns raw evidence with no conclusions; Codex evaluates.
- **DISPATCH** = `APP/scripts/security/codex-dispatch.sh` (0.9), the only route by which a Codex worker run is started and its result accepted.
- **PR-n** = Codex plan review round 1, finding n; **PR2-n** = round 2, finding n (16 to 26); **(a)** to **(d)** = the round 2 rulings. `C` section numbers (`C B.6`, `C AC-12`) cite the contract; `D §4.n` cites the decision's section 4 item n.

---

## 0. Header

### 0.1 Contract identity

| Item | Value |
|---|---|
| Contract | `CONTRACT`, round 2 |
| Contract SHA-256 | `25c7b02e61a7ce2f098e9610dd401ff612e0fb0076d26f26976ddfd8f100ac0e` (re-verified by this author on 2026-11-08 with `shasum -a 256`) |
| Round 1 SHA-256 | `b31686207d2707359debdaa8abe003ee88f022834478d41c64503c40d0298d60` (`SPINE/work/reviews/2026-11-08-cabinetshop-security-repair-contract-r1.md`) |
| Lane B contract decision | `DECISION` (APPROVED: contract round 2), with Claude's trailer binding the hash |
| Claude's challenge | `SPINE/work/reviews/2026-11-08-cabinetshop-security-repair-contract-r1-claude-challenge.md` |
| Inputs packet | `PACKET` (README, 01 to 08, `03-live-facts/`) |
| Binding sections | R1 to R9, AC-1 to AC-14, B.4 to B.10 (all bind this plan) |
| Plan review round 1 | Codex REJECT bound to plan sha256 `aec95037d2ba0061e268d29f0295f4599d5705410f34a80bdf0da98e31f6a997`; 6 blockers, 9 required changes |
| Plan review round 2 | Codex REJECT bound to plan sha256 `eaaab3466423e49d10d288cf490e89dcf9594bddd569cd2f726a5c8aa57ede51`; PR-3 and PR-12 resolved, the other 13 partly resolved; new findings PR2-16 to PR2-26; rulings (a) to (d). This round 3 resolves every item (r3 change log) |

### 0.2 Roles

| Role | Who |
|---|---|
| Executor (every build, test, git and connector step) | Claude |
| Plan review (this file) | Codex, adversarial, fresh context |
| Separate adversarial security pass (C B.8) | Codex, fresh context, against the frozen candidate SHA |
| Fresh blind acceptance (C B.7) | Codex, fresh context: authors the cases, scripts and expected outcomes and evaluates the raw evidence, through DISPATCH; Claude executes Codex's scripts verbatim (CDCE); hidden state through the separate read-only independent-audit exchange (phase 10) |
| Release approval (Lane B) | Codex, against the immutable candidate and the rollout record |
| Branch spend (Lane C item 1) | Frank. **Already given**: 2026-11-08 14:22 CST (20:22 UTC), button "Approve $2 branch" in reply to the full D §5 price line (PACKET `01-franks-words.md`, section "Added 2026-11-08 14:22 CST"). It covers one disposable branch, at most 72 hours, $0.01344/hour quoted, maximum total incremental spend $2 including all billable usage, provisioned only after Claude verifies that cap, deleted after evidence is saved and within the time or budget limit, never merged. No further request is put to Frank; a new request is made only if the readiness gate in phase 3a fails or a second environment is needed. |
| Branch cleanup owner | Claude (deletion, cost record, secrets removal; phase 12 step 6) |

### 0.3 Model and effort per phase and per dispatch (standing order, global item 7)

A session cannot reprice itself, so each step that needs a different model runs in a subagent or child session started with `model` and effort passed explicitly; no dispatch inherits by omission. Claude subagents are started with the Agent tool `model` parameter (`"fable"`, `"opus"`, `"sonnet"`, `"haiku"`) and the effort named in the brief's first line. **Codex dispatches (ruling (c)).** Every Codex run goes through DISPATCH (0.9), which always passes `-m gpt-6-astra` (the model named in `~/.codex/config.toml`, `model = "gpt-6-astra"`; intended effort `model_reasoning_effort = "high"`; both re-read at dispatch time and copied into the dispatch record). The worker has no effort option, so DISPATCH verifies the **effective** model and effort from the run's own log header (the worker log carries the lines `model: <name>` and `reasoning effort: <level>`, observed in `~/.codex-worker/logs/crafted-books/crafted-books-2b-acceptance-2.log` on 2026-11-08); a run whose header does not show `model: gpt-6-astra` and `reasoning effort: high` is rejected, whatever its output. There is no code path without `-m`. If the named model fails (nonzero child status, or an error naming the model), the dispatch stops; it is re-run only with another explicitly named supported model chosen under the routing rule of global item 7, with the reason, the replacement name and its verified header recorded in the dispatch record. Configuration establishes the intended model; only the verified header establishes what ran.

| Phase | Work | Model, effort |
|---|---|---|
| 1 | Identity record, evidence folder | Sonnet, low |
| 2 | Q7 renames, hash and equivalence scripts | Opus, medium (scripts); Sonnet, low (record) |
| 3 | Readiness gate and all-in cap verification (Fable, medium); creation, hygiene, polling, record (Sonnet, low) | as stated |
| 4 | Ledger and catalog equality, 27-versus-26 reconciliation | Opus, medium |
| 5 | Fixture scripts (Opus, medium); fixture data files and manifest (Sonnet, low) | as stated |
| 6 | Candidate SQL, INV, falsification, path inventory | Opus, high |
| 7 | Fingerprint, CANON, detector, helper evaluation, recovery table and SQL | Opus, high |
| 8 | Test files, stage scripts and execution | Opus, medium |
| 9 | Claude's security pass (Fable, high); Codex adversarial pass (DISPATCH, `-m gpt-6-astra`, effort high verified from the run header) | as stated |
| 10 | Blind brief and blind repository assembly (Sonnet, low); Codex probe, authoring and evaluation runs (DISPATCH, `-m gpt-6-astra`, effort high verified); CDCE execution of Codex-authored scripts (Opus, medium, `model: "opus"`); supplementary device runs (Sonnet, low); clean bootstrap (Opus, medium) | as stated |
| 11 | Rollout record packaging and release request (Fable, high); release decision (Codex, `-m gpt-6-astra`, effort high) | as stated |
| 12 | Production execution and observation (Fable, medium); cleanup and records (Sonnet, low) | as stated |

### 0.4 Working branch, staging, commit and push rules

- App repo branch: `security/release-1-membership-policy`, cut from local `main` at `fd934e6` (governance commit over `origin/main` `644e29d`).
- **Branch-preparation state check.** `git status --porcelain --untracked-files=all` must print exactly the lines of the phase 2 script's `expected_untracked` array and nothing else: the round 3 plan and the round 2 and round 3 change logs (all written by this plan's author), and the four scripts written at $0 before approval (`compare-ledger-files.mjs`, `p01-identity.sh`, `p02-q7-rename.sh`, `q7-receipt-note.mjs`). Every other $0 file in this plan is written after the phase 2 commit (timeline order 7 onward), so it cannot collide with this check. Any other line stops phase 2.
- `main` is never checked out for edits, merged into, or pushed in this release (`.frankos.json` `protected_branches: ["main","master"]`).
- `.frankos.json` has `allow_pre_review_commit: false`: nothing on the branch is committed before Codex approves this plan. After approval, commits on the branch are Lane A.
- **Exact-path staging.** Every commit is made by a bash script that runs `git add -- <path>...` and then immediately `git commit -m "<msg>" -- <the same paths>`, followed by `git diff --cached --quiet` (must succeed: nothing left staged) and `git status --porcelain` saved to EV. Never `-a`, never `git add .`, never a directory pathspec that could catch another session's file. `git mv` renames run inside the same script that commits them (phase 2, phase 12 step 7); nothing is staged across an MCP call or across phases. A script's ERR trap unstages and restores only that script's enumerated paths (each rename as both source and destination), never a directory, and is disarmed once the commit exists.
- Commit author `franklujan@gmail.com` (`git -c user.email=franklujan@gmail.com -c user.name="Frank Lujan" commit ...`).
- **Feature-branch push is not assumed non-deploying.** Before each `git push origin security/release-1-membership-policy`, the deploy-hook evidence is refreshed within the preceding 60 minutes and saved to `EV/<phase>/deploy-hooks-<UTC>.md`: (a) Vercel `list_projects` for the team and `get_project` for every project whose `link.repo` is `cabinetshop-io` (the round 1 fact F13 says the CabinetShop Vercel project links `homeowners-rep`, while `live/vercel-project.json` lines 132 to 140 show deployment metadata naming `githubRepo: cabinetshop-io`, so the link is re-read, not trusted); (b) `gh api repos/thefranklujan/cabinetshop-io/hooks` and `gh api repos/thefranklujan/cabinetshop-io/installations` where readable (read-only) for any deploy webhook or Git integration; (c) `git ls-tree -r --name-only HEAD .github` on the branch (expected empty); (d) Supabase: `list_branches` shows no Git-linked branch and `get_project` shows no GitHub integration for PROD. If any source shows a trigger that would build or deploy on a non-`main` push, the push waits for a recorded Lane B decision; the local commits stand.
- **Spine.** Spine commits (EV, review records, board file) use the same exact-path script; before committing, `git -C SPINE diff --cached --name-only` must be empty and after `git add -- <paths>` must list exactly the intended paths. The spine checkout is shared and carries other sessions' modified and untracked files (`work/packets/2026-10-31-crafted-books/...`, `docs/superpowers/specs/...`, `supabase/`, `work/reviews/assets/2026-11-01-open-threads-board/...` at the time of writing); those are never staged. Each spine commit is followed by `git -C SPINE push origin main` (global item 5: in the spine, commit and push to `main` without asking); a rejected push is resolved by `git -C SPINE pull --rebase origin main` limited to a clean index, then pushed again, and recorded.

### 0.5 Out of scope

Exactly the exclusions in C B.1 ("Explicit exclusions", seven bullets) and the later-release placements in C B.5, by reference. Also out of scope by C B.1: any function body, function owner, trigger, Auth setting, application runtime, dependency or Vercel setting change. If any phase finds such a change necessary, it stops that line of work and returns a scope amendment for challenge and review (C B.1 last paragraph); independent work continues.

### 0.6 Secrets handling (applies to every phase)

- No secret value enters a transcript, record, repo, memory or command line argument. Values move by blind relay: a CLI pipes into a file under `~/.secrets/cabinetshop-io/sec-r1/` (mode 600) and is verified by prefix and length only, for example `head -c 6 "$f"; wc -c < "$f"`.
- The branch's publishable (anon) key is public by design, but it still moves by relay so the same procedure covers the branch `service_role` key.
- Synthetic fixture passwords are generated locally (`openssl rand -base64 24 | tr -d '/+=' | head -c 24`), written straight to `~/.secrets/cabinetshop-io/sec-r1/<RUN>/<fixture-id>`, and read by scripts; never printed.
- The Supabase MCP `get_publishable_keys` tool is not used for the branch (it would print the key into the transcript); the CLI route in phase 3 replaces it.
- The branch's database password, the Supabase CLI access token and the Management API header file (phase 5b) follow the same relay: produced by a script straight into a mode 600 file, verified by prefix and length, never echoed.
- The branch database connection string (P-PSQL, 6d) lives in `~/.secrets/cabinetshop-io/sec-r1-priv/db.env`; raw Playwright HAR files (phase 10) live in `~/.secrets/cabinetshop-io/sec-r1-priv/<RUN>/har/`, both mode 600. Only redacted HAR copies leave that folder.

### 0.7 Execution shell and fail-closed orchestration (PR-14)

- Every command block in this plan is the body of a bash script under `APP/scripts/security/` (the script name is given above each block). Each script starts with `#!/usr/bin/env bash` and `set -euo pipefail`, is run as `bash <script> <args>`, and is never pasted into the interactive zsh. `pipefail` makes a pipeline fail when its producer fails; where the producer's own status must be recorded separately, the script captures `"${PIPESTATUS[0]}"` immediately after the pipeline (valid because the script is bash), and where a nonzero status is an expected outcome (for example `diff` reporting a difference) the script uses `rc=0; cmd || rc=$?` and records `rc`.
- The interpreter is the system bash (`/usr/bin/env bash` resolves to `/bin/bash`, GNU bash 3.2.57, checked 2026-11-08): scripts use no `mapfile`, no associative arrays and no other bash 4 feature, and never expand an empty array under `set -u`.
- Commands and arguments are held in bash arrays and expanded as `"${PSQL[@]}" ...`, never as a scalar string.
- A failure in any historical migration replay aborts the script before any candidate step (no `|| break`, no continue). Candidate steps run only after the replay script exits 0.
- Security test runs go through `scripts/security/run-suite.sh <label> <phase> <expected-cases-file> <EV dir>` (phase 8), which runs **each suite file as its own awaited `npx vitest run <file> --config vitest.security.config.ts --reporter=json --outputFile=<file>` invocation**, in the order of `tests/security/order.json`, stopping at the first failing file, and then `node scripts/security/assert-vitest-json.mjs`. The assertion script fails unless every expected test id is present with status `passed`, `numPendingTests` and `numTodoTests` are 0 in every file, no test is skipped, the total equals the expected count, and the observed file order (from each JSON's file-level `startTime` and `endTime`, whose presence is itself asserted) equals the manifest order with no overlap. A plain `npm test` (no `SEC_RUN`) is never counted as security evidence.
- MCP calls are made by Claude between scripts. A script that needs an MCP result reads it from the EV file Claude saved; every saved MCP result carries the database `now()` and the local `date -u +%FT%TZ` of the call. A script never assumes an MCP call succeeded: an EV file that is missing, empty, truncated (invalid JSON) or carries an error envelope fails the script.
- Each MCP `query` string is produced from a reviewed SQL file by `node scripts/security/emit-query.mjs <file>`, which writes the exact string to `EV/<phase>/sent/<name>.sql` and prints its SHA-256; Claude sends that string unchanged (no hand-escaping, which removes the round 1 backslash mismatch). Results saved by Claude are checked to name the same SHA in their EV record.

### 0.8 Execution graph, environment lives and fixture lifecycle (PR-4, PR-6, PR-7, PR-8; PR2-19, ruling (d))

The branch work runs as numbered stages. Each transition is defined once, here: a stage starts only when its **entry state** is checked and saved; exactly one **cleanup authority** may remove or restore objects in it; its **expected ledger**, **manifest** and **exit capture** are fixed in this table. Stages that share fixtures never overlap.

| Stage | Phase | Entry state (checked, saved) | Work | Cleanup authority | Expected ledger | Manifest | Exit capture |
|---|---|---|---|---|---|---|---|
| S0 | 3c, 3d | 3a gate passed; no branch | Create branch (LIFE-1); fix RUN0; read-only inventory; SEED-REMOVE for LIFE-1; outbound integrations disabled or proven inactive | Claude, the hygiene SQL of 3d only | 19 production versions | none | `EV/phase03/hygiene.json`; seed-removal record (2 removed, 0 remaining) |
| S1 | 4 | S0 exit; SEED-ZERO | Complete catalog and ledger captures on PROD and BR (E-PARITY, L-PARITY); a capture that errors or is incomplete is retaken, never used | none (read-only) | 19 | none | E-PARITY, L-PARITY, `catalog-diff.md` |
| S2 | 8 | catalog re-captured as E-S2a and equal to E-PARITY; ledger equal to L-PARITY; SEED-ZERO; no Auth user | Connector probes and F-RO cleanup selection (7.0); marker-visibility and psql-route probes (6d); forward atomicity probe; E-S2b; baseline INV falsification (each case one aborting statement, each followed by a capture equal to E-S2b); draft candidate apply; E-S2c, L-S2c and the ledger-and-DDL transaction observation; recovery and inverse atomicity probes; `reset_branch`; V-RESET for LIFE-2 (reset semantics observed, ruling (d)) | Claude: aborting statements need no cleanup; `reset_branch` is the only cleanup of the draft apply | 19; 19 plus 1 (draft); 19 after the reset | none | V-RESET record for LIFE-2 |
| S3 | 8 | the last S2 pass was clean on the bytes being frozen | Freeze; placeholder gate (ruling (b)); candidate commit (local only, no branch change) | none | 19 | none | `candidate-identity.md`, CANDIDATE_SHA |
| S4 | 3d, 5 | V-RESET for LIFE-2 passed; SEED-ZERO; no Auth user; no LOCK | LOCK `maintenance`; RUN1 fixed; allowlist RUN1; key relay; seeding; V-HYG; M-SEED; P-SEED (diagnostic); LOCK-RELEASE | seed and cleanup scripts in maintenance mode | 19 | RUN1 (`manifest.template.json`) | M-SEED pass, P-SEED |
| S5 | 5e, 8 | S4 exit; no LOCK | Baseline suites (`SEC_PHASE=baseline`), one file per vitest run; every created row in `created.jsonl` | none during the stage | 19 | RUN1 | vitest JSON per file; baseline records for AC-4, AC-5, AC-2 T2.7c and AC-9 |
| S6 | 8 | S5 exit | LOCK `maintenance`; cleanup by key; restore consumed principals; R-CHECK; CANON tests and detector falsification F0 to F8 with the timestamp cases (each restored); R-CHECK again; LOCK switched to `quiescent` | `cleanup-fixtures.mjs` in maintenance mode (the only authority) | 19 | RUN1 | R-CHECK pass (twice) |
| S7 | 8 | LOCK `quiescent`; `pgrep` empty | **Authoritative P0** at quiescence immediately before the apply: E0, P0, H0, D0, L0 inside one 10-minute window | none | 19 | RUN1 | E0, P0, H0, D0, L0 |
| S8 | 8 | S7 exit, inside its window | Apply the frozen candidate; L1 and binding; P1, E1, H1, D1 immediately after the apply, before any sign-in or request; LOCK-RELEASE | none | 19 plus 1 | RUN1 | L1, binding, P1, E1, H1, D1 |
| S9 | 8 | S8 exit; no LOCK | Candidate suites, one file per vitest run; AC-13; AC-6 variants; AC-14 rehearsal last, each rehearsal with its own immediate baseline (7.9) | each suite's own restore steps; AC-14 per 7.9 | 19 plus 1, plus exactly the rehearsal rows of 7.9, each relative to its immediate baseline | RUN1 | vitest JSON per file; AC-14 records |
| S10 | 8 | S9 exit | `reset_branch`; V-RESET for LIFE-3; LOCK `maintenance`; RUN2 fixed; allowlist RUN2; key relay re-checked; seeding of the pre-apply world; V-HYG; M-SEED; P-SEED (diagnostic); LOCK switched to `quiescent`; E0', P0', L0'; apply the frozen candidate once (S8 procedure without its release step); L1', binding, E1', P1'; AC-1 checks; LOCK switched to `maintenance` | maintenance-mode scripts | 19; then 19 plus 1 | RUN2 (`manifest.world.json`) | V-RESET for LIFE-3; E0', P0', L0', E1', P1', L1' |
| T23 | 10 | S10 exit; LOCK `maintenance` | RUN3 fixed; RUN3 consumable fixtures seeded in maintenance mode; V-HYG over {RUN2, RUN3}; R-CHECK against the RUN2 world plus the RUN3 manifest; ledger equal to L1'; catalog equal to E1'; LOCK-RELEASE | maintenance-mode scripts | 19 plus 1 | RUN2 world plus RUN3 (`manifest.consumable.json`) | T23 record |
| S11 | 10 | T23 exit; no LOCK | Blind run 1 (CDCE); R-BLIND (RUN3 to RUN4); blind run 2 | R-BLIND only | 19 plus 1 | {RUN2, RUN3}, then {RUN2, RUN4} | raw evidence per run; R-BLIND record |
| S12 | 10B | both blind runs saved; LOCK `maintenance` | Teardown; LIFE-CB; repository bootstrap with real Auth; SEED-REMOVE for LIFE-CB; RUNCB fixtures from the 10B manifest; own pre- and post-apply captures; candidate apply; real-Auth checks | the 10B scripts only | the 19 repository files under provider-assigned versions; then plus exactly 1 | RUNCB (`manifest.cleanboot.json`) | `EV/phase10B/clean-bootstrap.md` |
| S13 | 12 | evidence saved | Branch deletion, cost record | Claude | n/a | n/a | `EV/phase12/cost.md` |

Named procedures (each defined only here; stages invoke them by name):

- **SEED-REMOVE** (exactly once per LIFE): `branch-seed-remove.sql` (3d step 2) removes the two real seed rows from `public.platform_admins` and asserts that it removed exactly 2. It runs in S0 (LIFE-1), inside V-RESET (LIFE-2 and LIFE-3) and in 10B step 4 (LIFE-CB). Its wrapper `branch-seed-remove.sh <LIFE>` appends the LIFE's removal record (time, count) to `EV/phase08/lives.md` and refuses to run if that LIFE already has one.
- **SEED-ZERO** (every later check): `branch-seed-zero.sql` returns the count of `platform_admins` rows whose `lower(email)` does not match the address pattern of a RUN in force; it must be 0. It never deletes. No stage after a LIFE's SEED-REMOVE calls the removal again; the round 2 duplicate removal in S10 is withdrawn.
- **V-HYG** (before the first request of any RUN set and after every reset): `auth.users` count equals the number of manifest principals created so far for the RUNs in force, and every `auth.users.email` matches `^test-claude\+<RUN>-[a-z0-9-]+@example\.com$` (after `lower()`) for a RUN in force; zero rows that do not match; SEED-ZERO; storage objects and buckets zero; the outbound-integration inventory of phase 3d step 3 re-read and every item still disabled or inactive. Any failure is a hard stop for the stage.
- **V-RESET** (after every `reset_branch`; ruling (d)): the reset semantics are observed, not assumed. Pass requires the declared semantics **R-REPLAY**: `list_migrations` and the full ledger equal L-PARITY (`compare-ledgers.mjs --expect-count 19`); a complete catalog capture equal to E-PARITY; `platform_admins` holds exactly 2 rows that are not synthetic (the replayed seed), every other public table and `auth.users` hold 0 rows, storage 0. Then SEED-REMOVE for the new LIFE, SEED-ZERO, and V-HYG for an empty RUN set. Any other observation (rows kept, a different ledger, a catalog difference, seed rows absent) is a V-RESET failure that **blocks every dependent stage**; it is never recorded as environment state in a brief. No second environment is authorized; the only continuation is a new Lane B decision (Codex) on a reviewed alternative, and if that alternative is a second environment, a new priced authorization from Frank.
- **M-SEED**: the manifest comparison of phase 5d, for the manifests in force.
- **P-SEED** (diagnostic only): `fingerprint-all` and `fingerprint-keyed` captured right after M-SEED. It records the setup state and is the public-table reference of R-CHECK. It is never an equality requirement for `auth.users`, because legitimate sign-ins after seeding change Auth columns.
- **R-CHECK** (operational restoration check; S6, T23, R-BLIND): (1) M-SEED equal for the manifests in force; (2) every public table's `fingerprint-all` hash equal to P-SEED, or, where the manifest in force declares added rows (T23 and R-BLIND add the consumable RUN's rows), equal to P-SEED plus exactly those declared keys (`compare-fingerprints.mjs --declared <manifest>`); (3) `auth.users`: the set of ids equals the manifests in force, and every per-row difference from P-SEED is listed by column from `cols` (7.2) and limited to the volatile Auth columns; this part is diagnostic and recorded, not an equality requirement; (4) the created-objects ledger of the finished stage is empty after cleanup. Parts (1), (2) and (4) are pass conditions. R-CHECK never substitutes for P0 and P1: the authoritative pre-apply state is P0, captured at quiescence in S7 (and P0' in S10), and T10.1 requires P0 = P1 with no exception.
- **LOCK** (one file, `~/.secrets/cabinetshop-io/sec-r1/traffic.lock`, content `mode=<maintenance|quiescent> stage=<S> runs=<RUN list> created=<UTC>`): while it exists, `run-suite.sh`, every CDCE execution script, `p10-app-start.sh` and every DISPATCH run in mode `net` refuse to start, so no test traffic can begin. In `maintenance` mode, `seed-fixtures.mjs` and `cleanup-fixtures.mjs` run only with `--maintenance` and refuse without the lock in that mode; in `quiescent` mode every fixture script refuses as well, and `pgrep -f "vitest|seed-fixtures|cleanup-fixtures|next start|playwright"` must be empty. The mode is set only by `p08-lock.sh set <mode> <stage>`, which refuses a change from `quiescent` to `maintenance` unless the stage's post-apply captures are saved.
- **LOCK-RELEASE**: the lock is removed only by the S8 release step, `p08-lock.sh release <exit-evidence-file>`, which validates the exit evidence of the stage holding the lock (S4: M-SEED and V-HYG; S8: L1, binding, P1, E1, H1, D1; T23 and R-BLIND: R-CHECK, ledger equal to L1', catalog equal to E1'). S4, T23 and R-BLIND end by invoking that same step; no other code removes the file.
- **R-BLIND** (between blind runs; RUN3 to RUN4): LOCK `maintenance`; cleanup of every object created by run 1 and of every RUN3 consumable (by the created-objects ledger, plus a privileged sweep for any row referencing a RUN3 user id, synthetic only); restore of any RUN2 world row that run 1 consumed (privileged SQL by key, from the RUN2 manifest values); R-CHECK against the RUN2 world alone; RUN4 fixed; RUN4 consumables seeded in maintenance mode; V-HYG over {RUN2, RUN4}; R-CHECK against the RUN2 world plus the RUN4 manifest; ledger equal to L1'; catalog equal to E1'; LOCK-RELEASE. Run 2 starts only after these pass.

### 0.9 Codex dispatch adapter (PR-14, PR-15; PR2-26, ruling (c))

The installed worker (`~/.local/bin/codex-worker`, read 2026-11-08) records the child's status only as the stderr line `codex-worker: codex exited with status <n>` (the variable `CODEX_STATUS` inside `run_codex`) and then calls `report`, so the script's own exit status does not carry the child's status. It writes the brief to `~/.codex-worker/logs/<repo basename>/<name>.brief.md`, the full log (with the `model:` and `reasoning effort:` header lines) to `<name>.log` and the final message to `<name>.last.md`. Its guardrail block forbids any write to an external service and authorizes network use for reads only, and it rejects `--read-only --net`. Every Codex run in this plan therefore goes through this adapter, and a result is accepted only when it exits 0:

```bash
#!/usr/bin/env bash
# APP/scripts/security/codex-dispatch.sh <repo> <name> <read-only|net|write> <brief-file> <binding> <out-dir> [base]
set -euo pipefail
repo="${1:?repo}"; name="${2:?name}"; mode="${3:?mode}"; brief="${4:?brief}"; bind="${5:?binding}"; out="${6:?out dir}"; base="${7:-}"
[[ "$name" =~ ^[a-z0-9][a-z0-9-]{0,39}$ ]]
model="gpt-6-astra"
if [ -n "${SEC_CODEX_MODEL_OVERRIDE:-}" ]; then [ -s "$out/$name.model-override-reason.md" ]; model="$SEC_CODEX_MODEL_OVERRIDE"; fi
flags=()
case "$mode" in
  read-only) flags=(--read-only) ;;
  net) flags=(--net); [ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1/traffic.lock" ] ;;
  write) ;;
  *) exit 2 ;;
esac
[ -n "$base" ] && flags+=(-b "$base")
logs="$HOME/.codex-worker/logs/$(basename "$(git -C "$repo" rev-parse --show-toplevel)")"
[ ! -e "$logs/$name.log" ] && [ ! -e "$logs/$name.last.md" ]
nonce="SEC_R1_END_$(uuidgen | tr 'A-Z' 'a-z')"
sent="$out/$name.brief.sent.md"
{ cat "$brief"; printf '\n\nRESULT FORMAT (mandatory): the final message contains the exact line "BOUND: %s" and its last line is exactly "%s".\n' "$bind" "$nonce"; } > "$sent"
grep -E '^model = "gpt-6-astra"$' "$HOME/.codex/config.toml" > "$out/$name.config-model.txt"
grep -E '^model_reasoning_effort = "high"$' "$HOME/.codex/config.toml" > "$out/$name.config-effort.txt"
rc=0
codex-worker run -r "$repo" ${flags[@]+"${flags[@]}"} -m "$model" -n "$name" - < "$sent" > "$out/$name.stdout" 2> "$out/$name.stderr" || rc=$?
{ echo "worker_exit=$rc"; echo "model_arg=$model"; echo "binding=$bind"; echo "nonce=$nonce"; } > "$out/$name.dispatch.txt"
n=$(grep -c '^codex-worker: codex exited with status [0-9][0-9]*$' "$out/$name.stderr" || true)
[ "$n" -eq 1 ]
st=$(sed -n 's/^codex-worker: codex exited with status \([0-9][0-9]*\)$/\1/p' "$out/$name.stderr")
echo "codex_status=$st" >> "$out/$name.dispatch.txt"
[ "$st" = "0" ]
cp "$logs/$name.log" "$logs/$name.last.md" "$logs/$name.brief.md" "$out/"
[ "$(cat "$out/$name.brief.md")" = "$(cat "$sent")" ]
grep -qx "model: $model" "$out/$name.log"
grep -qx "reasoning effort: high" "$out/$name.log"
[ -s "$out/$name.last.md" ]
grep -qxF "BOUND: $bind" "$out/$name.last.md"
[ "$(tail -n 1 "$out/$name.last.md" | tr -d '\r')" = "$nonce" ]
echo "DISPATCH_OK" >> "$out/$name.dispatch.txt"
```

The child status comes from the worker's own recorded status line (exactly one such line, value 0), not from the script's exit status. An absent final message, a final message without the exact `BOUND:` line for the requested binding (the candidate hash, and where named RAW, STORED or the RUN), or one whose last line is not this dispatch's nonce (truncation) fails the dispatch; the files are kept as evidence of the failure but never read as a verdict. A failure is retried only as a fresh run with a new name. The verdict itself (for example `VERDICT: APPROVE`) is read by the calling phase only after `DISPATCH_OK`. `SEC_CODEX_MODEL_OVERRIDE` is the only way another model is used, it requires a written reason beside the result (ruling (c)), and the header check then verifies that model.

---

## 1. Phases

Each phase lists: goal; steps; files; ACs served; exit evidence; owner and model; gate; blocked by.

### Phase 1. Contract identity, delta comparison and evidence folder (D §4.1)

**Goal.** Bind the plan to the round 2 contract and decision, and create the evidence folder that every later phase writes to.

**Steps.** Script `APP/scripts/security/p01-identity.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
SPINE="/Users/franklujan/Crafted & Company/Code/CraftedAndCo"
cd "$SPINE"
EV="work/reviews/assets/2026-11-08-cabinetshop-security-r1"
mkdir -p "$EV"/{phase01,phase02,phase03,phase04,phase05,phase06,phase07,phase08,phase09,phase10,phase11,phase12}
shasum -a 256 work/reviews/2026-11-08-cabinetshop-security-repair-contract-r1.md \
              work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2.md \
              work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2-codex-decision.md \
              work/reviews/2026-11-08-cabinetshop-security-repair-contract-r1-claude-challenge.md \
              work/reviews/2026-11-08-cabinetshop-security-repair-plan-review.md > "$EV/phase01/hashes.txt"
rc=0
diff -u work/reviews/2026-11-08-cabinetshop-security-repair-contract-r1.md \
        work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2.md > "$EV/phase01/r1-to-r2.diff" || rc=$?
[ "$rc" -eq 1 ] || { echo "diff exit $rc (expected 1: files differ)"; exit 1; }
echo "diff_exit=$rc" >> "$EV/phase01/hashes.txt"
hunks=$(grep -c '^@@' "$EV/phase01/r1-to-r2.diff")
echo "hunks=$hunks" >> "$EV/phase01/hashes.txt"
[ "$hunks" -eq 21 ] || { echo "expected 21 hunks (decision trailer), found $hunks"; exit 1; }
grep -q '25c7b02e61a7ce2f098e9610dd401ff612e0fb0076d26f26976ddfd8f100ac0e  work/reviews/2026-11-08-cabinetshop-security-repair-contract-r2.md' "$EV/phase01/hashes.txt"
shasum -a 256 "/Users/franklujan/Crafted & Company/Code/cabinetshop-io/docs/superpowers/plans/2026-11-08-security-repair-release-1-plan.md" >> "$EV/phase01/hashes.txt"
```

Then write `EV/phase01/identity.md`: the table in 0.1, the 21-hunk mapping to the twelve delta items (copied from the decision trailer, each hunk line range listed), the approved plan's SHA-256 once Codex approves it, Frank's 14:22 CST authorization quoted with its source, and the evidence links (PACKET files by name).

**Files.** `APP/scripts/security/p01-identity.sh`; `EV/phase01/hashes.txt`, `EV/phase01/r1-to-r2.diff`, `EV/phase01/identity.md`.
**ACs served.** Rollout record items 1 and 2 (C B.7); R9.
**Exit evidence.** Script exit 0; contract hash line equals `25c7b02e...0ac0e`; hunk count 21; plan hash recorded against the Codex plan approval record.
**Owner, model.** Claude, Sonnet low (subagent, `model: "sonnet"`).
**Gate.** A. Codex sees it as part of the plan review.
**Blocked by.** Nothing. $0.

### Phase 2. Q7 filename reconciliation and working branch (D §4.2, C B.6 "Q7 decision")

**Goal.** Align the five July repository filenames with the live ledger versions, without changing SQL bytes, without touching the production ledger, on the working branch, with the renames staged and committed by one script.

**Precondition.** Codex has approved this plan (`allow_pre_review_commit: false`).

**Steps.**

0. Before the script runs ($0, read-only), Claude saves the live ledger: `mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"ibarpcoigmpnicljeyzu","query":"select now() as queried_at, json_agg(json_build_object('version',version,'name',name,'statements',statements) order by version) as rows from supabase_migrations.schema_migrations;"})` to `EV/phase02/ledger-live.json`. The comparison script `APP/scripts/security/compare-ledger-files.mjs` and this phase's script already exist (written at $0, untracked, named in the 0.4 state check).

1. Script `APP/scripts/security/p02-q7-rename.sh` (one run does every step below; every path it stages, commits or restores is named explicitly, each of the five renames as both source and destination; any failure before the commit runs the trap, which touches only those exact paths; PR2-26):

```bash
#!/usr/bin/env bash
set -euo pipefail
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"
EV="/Users/franklujan/Crafted & Company/Code/CraftedAndCo/work/reviews/assets/2026-11-08-cabinetshop-security-r1"
cd "$APP"
M=supabase/migrations
src=("$M/20260713160000_phase2_tasks_and_member_emails.sql"
     "$M/20260713161000_phase3_job_messages.sql"
     "$M/20260713162000_phase4_job_templates.sql"
     "$M/20260713170000_public_lead_capture.sql"
     "$M/20260713171000_same_workspace_enforcement.sql")
dst=("$M/20260714163250_phase2_tasks_and_member_emails.sql"
     "$M/20260714163306_phase3_job_messages.sql"
     "$M/20260714163323_phase4_job_templates.sql"
     "$M/20260714163359_public_lead_capture.sql"
     "$M/20260714163421_same_workspace_enforcement.sql")
plans=(docs/superpowers/plans/2026-11-08-security-repair-release-1-plan.md
       docs/superpowers/plans/2026-11-08-security-repair-release-1-plan-r2-changelog.md
       docs/superpowers/plans/2026-11-08-security-repair-release-1-plan-r3-changelog.md)
scripts=(scripts/security/compare-ledger-files.mjs scripts/security/p01-identity.sh
         scripts/security/p02-q7-rename.sh scripts/security/q7-receipt-note.mjs)
receipt=docs/RECEIPT_2026_07_13_STABILIZATION.md
paths=("${src[@]}" "${dst[@]}" "$receipt" "${scripts[@]}" "${plans[@]}")
undo() {
  git restore --staged -- "${paths[@]}" 2>/dev/null || true
  git restore --worktree -- "${src[@]}" "$receipt" 2>/dev/null || true
  for d in "${dst[@]}"; do if [ -e "$d" ]; then rm -f -- "$d"; fi; done
}
expected_untracked=(
  "?? docs/superpowers/plans/2026-11-08-security-repair-release-1-plan-r2-changelog.md"
  "?? docs/superpowers/plans/2026-11-08-security-repair-release-1-plan-r3-changelog.md"
  "?? docs/superpowers/plans/2026-11-08-security-repair-release-1-plan.md"
  "?? scripts/security/compare-ledger-files.mjs"
  "?? scripts/security/p01-identity.sh"
  "?? scripts/security/p02-q7-rename.sh"
  "?? scripts/security/q7-receipt-note.mjs"
)
diff <(git status --porcelain --untracked-files=all | sort) <(printf '%s\n' "${expected_untracked[@]}" | sort)
[ -z "$(git diff --cached --name-only)" ]
for s in "${src[@]}"; do [ -f "$s" ]; done
for d in "${dst[@]}"; do [ ! -e "$d" ]; done
git switch -c security/release-1-membership-policy fd934e6
trap undo ERR
shasum -a 256 "$M"/*.sql > "$EV/phase02/sha256-before.txt"
i=0; while [ "$i" -lt 5 ]; do git mv -- "${src[$i]}" "${dst[$i]}"; i=$((i+1)); done
shasum -a 256 "$M"/*.sql > "$EV/phase02/sha256-after.txt"
diff <(awk '{print $1}' "$EV/phase02/sha256-before.txt" | sort) <(awk '{print $1}' "$EV/phase02/sha256-after.txt" | sort)
echo HASHES_IDENTICAL > "$EV/phase02/hash-check.txt"
n=$(ls "$M"/*.sql | wc -l | tr -d ' '); [ "$n" -eq 19 ]
[ -z "$(ls "$M" | sed 's/_.*//' | sort | uniq -d)" ]
node scripts/security/compare-ledger-files.mjs --ledger "$EV/phase02/ledger-live.json" --dir "$M" --out "$EV/phase02/equivalence.md"
rc=0
grep -rn --exclude-dir=node_modules --exclude-dir=.next --exclude-dir=.git \
  -e 20260713160000 -e 20260713161000 -e 20260713162000 -e 20260713170000 -e 20260713171000 . > "$EV/phase02/references.txt" || rc=$?
[ "$rc" -le 1 ]
allowed_refs=("./$receipt" "./${plans[0]}" "./${plans[1]}" "./${plans[2]}" "./scripts/security/p02-q7-rename.sh" "./scripts/security/compare-ledger-files.mjs")
[ -z "$(comm -23 <(cut -d: -f1 "$EV/phase02/references.txt" | sort -u) <(printf '%s\n' "${allowed_refs[@]}" | sort -u))" ]
node scripts/security/q7-receipt-note.mjs "$receipt"
git add -- "${dst[@]}" "$receipt" "${scripts[@]}" "${plans[@]}"
diff <(git diff --cached --name-only --no-renames | sort) <(printf '%s\n' "${paths[@]}" | sort)
git -c user.email=franklujan@gmail.com -c user.name="Frank Lujan" commit -m "Security r1: align five July migration filenames with live ledger versions (Q7)

SQL bytes unchanged (sha256 before/after identical); production ledger untouched.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" -- "${paths[@]}"
trap - ERR
git diff --cached --quiet
git show --stat HEAD > "$EV/phase02/commit.txt"
git status --porcelain --untracked-files=all > "$EV/phase02/status-after.txt"
```

The staged set is compared with the enumerated 18 paths (five sources as deletions, five destinations, the receipt, four scripts, three plan documents) before the commit, and the commit names the same paths. The trap is armed only after the branch switch and disarmed immediately after the commit, so it can never remove a committed file; it never names a directory. A reference to an old filename in any file outside `allowed_refs` stops the script; such a file is then added to the enumerated paths by a reviewed edit of the script before the rerun, never by a directory pathspec.

`compare-ledger-files.mjs` joins on full version and reports for each of 19 rows: version match, name match, raw-text equality, whitespace-normalized equality, comment-stripped plus whitespace-normalized equality (the two normalizations of `live/migrations-diff.md`), and SHA-256 of each normalized form. Exit 0 only if all 19 versions match one file each and all 19 are equal at least after comment stripping. The comment stripper tokenizes single-quoted strings and dollar-quoted bodies before stripping, and the output repeats the caveat of `live/migrations-diff.md`.

2. References. The known hit is `docs/RECEIPT_2026_07_13_STABILIZATION.md` lines 58 and 59. That receipt is a dated historical record, so its text is not rewritten; `q7-receipt-note.mjs` appends this note directly under line 59: "Renamed on branch security/release-1-membership-policy to the live ledger versions (20260714163359, 20260714163421 and three others); mapping in the release-1 rollout record." Any README or doc that points at a filename as a current path is updated in the same script before `git add`. Spine hits are historical review records and stay unchanged; the mapping is recorded once in `EV/phase02/q7-mapping.md` (the C B.6 table plus both hash columns) and committed by the spine script.

**Files.** Renamed: the five migrations. New: `APP/scripts/security/compare-ledger-files.mjs`, `APP/scripts/security/q7-receipt-note.mjs`, `APP/scripts/security/p02-q7-rename.sh`, and `APP/scripts/security/p01-identity.sh` from phase 1 (committed here). Changed: `APP/docs/RECEIPT_2026_07_13_STABILIZATION.md` (appended note only). EV: `ledger-live.json`, `sha256-before.txt`, `sha256-after.txt`, `hash-check.txt`, `equivalence.md`, `references.txt`, `q7-mapping.md`, `commit.txt`, `status-after.txt`.
**ACs served.** AC-1 (ledger equality precondition), R9, C B.6.
**Exit evidence.** Script exit 0; `HASHES_IDENTICAL`; `equivalence.md` 19 of 19 matched and equal after comment stripping; 19 files, no duplicate version; commit SHA recorded; nothing staged afterwards.
**Owner, model.** Claude; Opus medium writes the scripts (`model: "opus"`), Sonnet low runs and records (`model: "sonnet"`).
**Gate.** A (inside this approved plan). Codex reviews the mapping evidence during the candidate security pass.
**Blocked by.** Plan approval only. $0.

### Phase 3. Branch readiness gate, recorded authorization, creation and hygiene (D §4.3, C B.6)

**Goal.** Verify the all-in cap before any spend under the authorization Frank already gave; create one branch with no production data, Auth users or storage objects; fix RUN0; remove the real seed rows once for LIFE-1; disable or prove inactive every unrelated outbound integration; and only at S4 (after the S2 rehearsal and its reset) add synthetic allowlist rows and relay keys.

**3a. $0 readiness gate (before creation).** Independent of the branch; Fable medium for the spend judgment.

1. Confirm no branch exists and record the org plan:

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__list_branches({"project_id":"ibarpcoigmpnicljeyzu"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__get_organization({"id":"iliringoowyiowdngkuy"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__get_project({"id":"ibarpcoigmpnicljeyzu"})
```

2. Refresh the hourly price (read-only): `mcp__e4279b55-80b7-42af-81c5-997712a62bf3__get_cost({"type":"branch","organization_id":"iliringoowyiowdngkuy"})`. Follow-up §11 (20:24 UTC) already shows $0.01344/h, plan `pro`, no branches; this refresh is repeated within 60 minutes of creation.
3. All-in categories, read-only: `mcp__e4279b55-80b7-42af-81c5-997712a62bf3__search_docs` with "branching billing", "branch compute", "branch disk size billing", "branching GitHub integration required", "branch configuration copy auth", "reset branch migrations", "rebase branch", and the org Billing and Usage pages in Frank's Chrome through the extension (read-only; no setting changed; if the extension is not connected, say so in one line and use only the docs and MCP reads). Record in `EV/phase03/price.md`: the hourly compute rate; whether disk, egress, Auth MAU, storage, log volume and any per-branch fee bill separately and at what rate; whether included Pro compute credits offset branch hours; billing granularity (partial hours rounded or not); billing-data delay.
4. **Readiness gate (the "provisioned only after Claude verifies that cap" condition).** `price.md` computes a worst case: 72 h x hourly rate, plus each separately billed category at its documented rate times a stated upper bound for this plan's usage (for example disk: provisioned size x 72 h; MAU: at most 120 synthetic sign-ups; egress: at most 1 GB), plus a rounding margin of one billing unit per category. The gate passes only if the worst case is at most $2.00 and the billing-data delay is known. Usage reads are scheduled at T0+24 h, T0+48 h and at deletion; the delete-early rule is the first reading at or above $1.50 or T0 + 60 h, whichever comes first. If any category cannot be bounded so the worst case stays at or under $2, no branch is created and a revised priced request goes to Frank (the only case in this plan that returns to him on spend).
5. Route facts recorded with source (tool description, docs, or "unknown until observed"): (a) `create_branch` applies "all migrations from the main project to a fresh branch database" and "production data will not carry over" (tool description, read 2026-11-08); (b) `reset_branch` "Resets migrations of a development branch. Any untracked data or schema changes will be lost", with optional `migration_version` "Reset your development branch to a specific migration version" (tool description); whether it replays from the branch's own ledger or from the main project's is recorded from docs and is otherwise unknown until S2 observes it; (c) `rebase_branch` "run[s] any newer migrations from production onto this branch" (tool description); it is not used in this plan because production has no newer migration and the plan never wants production's later state on the branch; (d) whether branch Auth configuration, custom SMTP, Auth hooks and database webhooks are copied from PROD.
6. Probe the Auth configuration read route for the branch (phase 5b order: Management API through the CLI login first, Chrome second) and the production Q1 read in the same session.

**3b. Authorization: recorded, not requested.** `EV/phase03/authorization.md` quotes Frank's 14:22 CST (20:22 UTC) approval with its source path, the full price line it answered, and Claude's verification that the 3a gate passed (worst case, rate, refresh time). If the refreshed hourly rate differs from $0.01344, creation does not proceed; the difference goes to Frank as a new priced line.

**3c. Creation (after the 3a gate passes).**

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__create_branch({"project_id":"ibarpcoigmpnicljeyzu","name":"sec-r1-test"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__list_branches({"project_id":"ibarpcoigmpnicljeyzu"})   # poll until healthy; record <BRANCH_ID>, <BRANCH_REF>, created_at (T0)
```

Per the tool description, `create_branch` is called first without `confirm_cost_id`; if the server asks for one, `get_cost` and `confirm_cost({"type":"branch","recurrence":"hourly","amount":0.01344})` are called under Frank's recorded authorization and the call is retried. T0 starts the 72-hour clock; the deletion deadline `T0 + 60 h` is written into `EV/phase03/branch.md` and into a one-time scheduled reminder (`mcp__scheduled-tasks__create_scheduled_task`, "delete branch sec-r1-test or record why it is already deleted"; owner Claude).

**3d. Branch hygiene, in this order, before any key relay or test traffic (PR-6).**

0. **Fix RUN0** (`r1-<UTC yyyymmddHHMM>` at this moment) in `EV/phase03/run.md` and `EV/phase08/runs.md`. No transformation precedes it. No identity is ever created under RUN0.
1. **Read-only inventory** (`APP/tests/security/sql/hygiene-inventory.sql`, emitted by `emit-query.mjs`):

```sql
select now() as queried_at,
 (select count(*) from auth.users) as auth_users,
 (select count(*) from auth.identities) as auth_identities,
 (select count(*) from storage.objects) as storage_objects,
 (select count(*) from storage.buckets) as buckets,
 (select json_object_agg(c.relname, (xpath('/row/n/text()', query_to_xml(format('select count(*) as n from %I.%I', n.nspname, c.relname), false, true, '')))[1]::text::bigint)
    from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relkind in ('r','p')) as public_row_counts,
 (select count(*) from public.platform_admins) as platform_admin_rows,
 (select json_agg(json_build_object('n',evtname,'e',evtevent,'f',evtfoid::regprocedure::text,'enabled',evtenabled)) from pg_event_trigger) as event_triggers,
 (select json_agg(json_build_object('ext',extname,'v',extversion) order by extname) from pg_extension) as extensions,
 (select case when to_regclass('supabase_functions.hooks') is null then null else (select count(*) from supabase_functions.hooks) end) as db_webhooks,
 (select case when to_regclass('cron.job') is null then null else (select count(*) from cron.job) end) as cron_jobs,
 (select json_agg(json_build_object('rel',t.tgrelid::regclass::text,'tg',t.tgname,'f',t.tgfoid::regprocedure::text)) from pg_trigger t join pg_proc p on p.oid = t.tgfoid
    where not t.tgisinternal and (p.prosrc ilike '%net.http%' or p.prosrc ilike '%http_request%' or p.prosrc ilike '%supabase_functions%')) as http_calling_triggers;
```

(`cron.job` count uses `to_regclass` so the query runs whether or not pg_cron is installed; the actual query text is generated so that a missing relation is never referenced in a parsed statement: `emit-query.mjs` drops the clause when the preceding `select to_regclass(...)` call returned null.) Plus `list_edge_functions({"project_id":"<BRANCH_REF>"})`.

   **Expected:** `auth_users` 0, `auth_identities` 0, storage 0, every public table 0 except `platform_admins` = 2 (the two seed rows from `supabase/migrations/20260408181156_invites_and_platform_admin.sql` line 69; the values are never selected), no edge function, no database webhook, no cron job, no HTTP-calling trigger. **Any other row anywhere is unexpected production data: hard stop.** On a hard stop no key is relayed, no client is exposed, the evidence (counts only) is saved, Codex is told, and the branch is deleted after evidence is saved unless Codex rules otherwise.
2. **Real-seed removal only: SEED-REMOVE for LIFE-1** (`APP/scripts/security/branch-seed-remove.sql`, run by `branch-seed-remove.sh LIFE-1`, SHA-256 recorded; exactly once per LIFE (0.8); the original migration file is not modified and its `shasum` is re-checked against `EV/phase02/sha256-after.txt`):

```sql
begin;
do $s$
declare v_n int;
begin
  delete from public.platform_admins;
  get diagnostics v_n = row_count;
  if v_n <> 2 then raise exception 'seed removal: expected 2 seed rows, removed %', v_n; end if;
end
$s$;
commit;
select now() as queried_at, count(*) as remaining from public.platform_admins;
```

   Expected `remaining` 0. No fixture or allowlist row is inserted here.
3. **Outbound integrations: disable or prove inactive** (recorded in `EV/phase03/integrations.md`, before and after values, non-secret only): custom SMTP sender (Auth config `smtp_host` present or absent; if present, cleared on the branch); every Auth hook type (custom access token, send email, send SMS, MFA verification, password verification; each disabled on the branch if copied); third-party OAuth providers (each disabled on the branch if enabled; the app uses email and password only, `live/auth-config.md`); database webhooks (`supabase_functions.hooks` rows: each webhook trigger dropped on the branch only if present); `pg_net` HTTP-calling triggers (dropped on the branch only if present); cron jobs (`cron.unschedule` on the branch only if present); edge functions (none expected; if present, proven inactive: no trigger, cron job or hook references them, and no public URL is invoked by any test); Realtime and log drains (read only; noted). Each branch configuration change is Lane A inside this plan and is made through the route in phase 5b. Integrations that exist on PROD are never touched.
4. Phase 4 parity (S1) and the S2 rehearsal with its reset run next. Only at S4, after V-RESET for LIFE-2, under LOCK `maintenance`:
5. **Synthetic allowlist bound to the current RUN** (`APP/scripts/security/branch-allowlist.sql.tmpl`, rendered with the RUN by `emit-query.mjs`, SHA-256 of the rendered file recorded):

```sql
begin;
insert into public.platform_admins(email) values
  ('test-claude+<RUN>-plat@example.com'),
  ('Test-Claude+<RUN>-Plat-Mixed@Example.com'),
  ('test-claude+<RUN>-plat-ghost@example.com'),
  ('test-claude+<RUN>-plat-ghost2@example.com'),
  ('test-claude+<RUN>-plat-b@example.com'),
  ('Test-Claude+<RUN>-Plat-Mixed-B@Example.com'),
  ('test-claude+<RUN>-plat-ghost-b@example.com');
commit;
select now() as queried_at, count(*) as n,
       bool_and(lower(email) like 'test-claude+' || lower('<RUN>') || '-%@example.com') as all_current_run
  from public.platform_admins;
```

   The three `-b` rows are the dedicated AC-9 baseline identities (PR2-20) and are rendered only for RUN1; for RUN2 and RUNCB the template renders the first four rows. The `platform_admins` column list is read first (`select column_name, is_nullable, column_default from information_schema.columns where table_schema='public' and table_name='platform_admins'`); if another column is required, the template lists it and is re-hashed before running. Expected `n` 7 for RUN1 and 4 for RUN2 and RUNCB, `all_current_run` true.

**3e. Key relay (no values in transcript).** Script `APP/scripts/security/p03-key-relay.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
ref="${1:?branch ref}"
[ "$ref" != "ibarpcoigmpnicljeyzu" ]
d="$HOME/.secrets/cabinetshop-io/sec-r1"; p="$HOME/.secrets/cabinetshop-io/sec-r1-priv"; umask 077; mkdir -p "$d" "$p"; chmod 700 "$p"
SB=(/Users/franklujan/.local/bin/supabase projects api-keys --project-ref "$ref" -o json)
"${SB[@]}" | /usr/bin/python3 -I -c 'import json,sys,os
k={x["name"]:x["api_key"] for x in json.load(sys.stdin)}
d=os.path.expanduser("~/.secrets/cabinetshop-io/sec-r1"); p=os.path.expanduser("~/.secrets/cabinetshop-io/sec-r1-priv")
open(d+"/anon","w").write(k["anon"]); open(p+"/service_role","w").write(k["service_role"])'
chmod 600 "$d/anon" "$p/service_role"
for f in "$d/anon" "$p/service_role"; do printf '%s prefix=%s len=%s\n' "${f##*/}" "$(head -c 3 "$f")" "$(wc -c < "$f" | tr -d ' ')"; done
printf 'https://%s.supabase.co' "$ref" > "$d/url"
```

If the CLI's JSON shape differs (new-style `sb_publishable_` / `sb_secret_` keys), the Python reads the matching names and the prefix check confirms the type; if the subcommand is unavailable, the fallback is the branch dashboard API settings page through Chrome with the clipboard relay (`pbpaste > file`, `pbcopy </dev/null`), never `get_publishable_keys`. The `service_role` key lives in `sec-r1-priv/`, a folder never named in any Codex brief, so the folder shared with the blind runs never contains it. V-HYG runs after the relay and before the first request.

**Files.** `EV/phase03/price.md`, `authorization.md`, `branch.md`, `run.md`, `hygiene.json`, `integrations.md`; `APP/tests/security/sql/hygiene-inventory.sql`, `APP/scripts/security/branch-seed-remove.sql`, `APP/scripts/security/branch-allowlist.sql.tmpl`, `APP/scripts/security/p03-key-relay.sh`.
**ACs served.** AC-1 (environment validity), C B.6.
**Exit evidence.** Readiness gate passed with worst case at or under $2; authorization quoted; `list_branches` healthy row; inventory as expected; 2 seed rows removed for LIFE-1 and 0 remaining before parity; integrations disabled or proven inactive; at S4, 7 synthetic allowlist rows bound to RUN1; key files present with expected prefix and length; V-HYG pass.
**Owner, model.** Claude; Fable medium for 3a and 3b (`model: "fable"`), Sonnet low for 3c to 3e (`model: "sonnet"`).
**Gate.** A (Frank's Lane C authorization is already recorded; the gate is Claude's cap verification).
**Blocked by.** 3a: nothing ($0). 3c onward: the 3a gate. 3d step 5 and 3e: the S2 exit (V-RESET for LIFE-2).

### Phase 4. Migration-list and schema equality before fixtures (D §4.4, C AC-1, PR-9)

**Goal.** Before any fixture exists (stage S1), prove the branch's historical ledger equals PROD's 19 versions, equals the reconciled repository, has no repair migration, and that schema, columns, views, policies, functions, triggers, event triggers, constraints, ownership, schema ACLs, extensions, role settings, RLS flags and effective privileges match PROD except for the declared seed removal. Reconcile the 27-versus-26 table count. The result E-PARITY is the reference for V-RESET.

**Steps.**

1. Ledgers (timestamped, same minute):

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__list_migrations({"project_id":"ibarpcoigmpnicljeyzu"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__list_migrations({"project_id":"<BRANCH_REF>"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"ibarpcoigmpnicljeyzu","query":"select now() as queried_at, json_agg(json_build_object('version',version,'name',name,'statements',statements,'stmt_sha256',encode(sha256(convert_to(to_jsonb(statements)::text,'UTF8')),'hex')) order by version) as rows from supabase_migrations.schema_migrations;"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"<BRANCH_REF>","query":"<the same query>"})
```

Save as `EV/phase04/ledger-prod.json`, `ledger-branch.json`, `ledger-prod-full.json`, `ledger-branch-full.json`. Script `APP/scripts/security/p04-ledgers.sh` runs:

```bash
node scripts/security/compare-ledgers.mjs --prod "$EV/phase04/ledger-prod.json" --branch "$EV/phase04/ledger-branch.json" \
  --prod-full "$EV/phase04/ledger-prod-full.json" --branch-full "$EV/phase04/ledger-branch-full.json" \
  --repo supabase/migrations --expect-count 19 --max-version 20260714163421 --out "$EV/phase04/ledger-compare.md"
```

The script fails (exit 1) on any missing, additional or duplicate version, any name mismatch, any version later than `20260714163421`, or any `stmt_sha256` difference between branch and PROD; it also runs the phase 2 statement-equivalence check between the branch's replayed statements and the repository files.

2. Catalog fingerprint on both projects, defined once as `APP/tests/security/sql/catalog-fingerprint.sql` (a single read-only SELECT; the result carries complete definitions, not only names):

```sql
select now() as queried_at, current_setting('server_version') as server_version, json_build_object(
 'tables', (select json_agg(json_build_object('rel', c.oid::regclass::text, 'kind', c.relkind, 'owner', pg_get_userbyid(c.relowner),
            'rls', c.relrowsecurity, 'force', c.relforcerowsecurity,
            'acl', (select json_agg(json_build_object('grantee', case a.grantee when 0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end, 'priv', a.privilege_type, 'grantable', a.is_grantable)
                    order by case a.grantee when 0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end, a.privilege_type)
                    from aclexplode(coalesce(c.relacl, acldefault(case when c.relkind = 'S' then 's' else 'r' end, c.relowner))) a))
            order by c.oid::regclass::text)
            from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relkind in ('r','p','v','m','f','S')),
 'columns', (select json_agg(json_build_object('rel', a.attrelid::regclass::text, 'n', a.attnum, 'col', a.attname,
            'type', format_type(a.atttypid, a.atttypmod), 'notnull', a.attnotnull,
            'default', pg_get_expr(d.adbin, d.adrelid), 'identity', a.attidentity, 'generated', a.attgenerated,
            'collation', (select collname from pg_collation where oid = a.attcollation and a.attcollation <> 0),
            'raw_acl_null', a.attacl is null,
            'acl', (select json_agg(json_build_object('grantee', case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end, 'priv', x.privilege_type)
                    order by case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end, x.privilege_type) from aclexplode(a.attacl) x))
            order by a.attrelid::regclass::text, a.attnum)
            from pg_attribute a join pg_class c on c.oid = a.attrelid join pg_namespace n on n.oid = c.relnamespace
            left join pg_attrdef d on d.adrelid = a.attrelid and d.adnum = a.attnum
            where n.nspname = 'public' and c.relkind in ('r','p','v','m','f') and a.attnum > 0 and not a.attisdropped),
 'views', (select json_agg(json_build_object('rel', c.oid::regclass::text, 'kind', c.relkind, 'def', pg_get_viewdef(c.oid, true),
            'options', c.reloptions) order by c.oid::regclass::text)
            from pg_class c join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public' and c.relkind in ('v','m')),
 'policies', (select json_agg(json_build_object('t', tablename, 'p', policyname, 'perm', permissive, 'roles', roles, 'cmd', cmd, 'qual', qual, 'wc', with_check) order by tablename, policyname)
            from pg_policies where schemaname in ('public','storage','auth')),
 'functions', (select json_agg(json_build_object('sig', p.oid::regprocedure::text, 'owner', pg_get_userbyid(p.proowner), 'secdef', p.prosecdef, 'config', p.proconfig,
            'volatile', p.provolatile, 'lang', (select lanname from pg_language where oid = p.prolang),
            'acl', (select json_agg(json_build_object('grantee', case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end, 'priv', x.privilege_type)
                    order by case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end) from aclexplode(coalesce(p.proacl, acldefault('f', p.proowner))) x),
            'md5', md5(pg_get_functiondef(p.oid))) order by p.oid::regprocedure::text)
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'public' and p.prokind in ('f','p')),
 'auth_functions_md5', (select json_object_agg(p.oid::regprocedure::text, md5(pg_get_functiondef(p.oid)) order by p.oid::regprocedure::text)
            from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'auth' and p.prokind = 'f'),
 'triggers', (select json_agg(json_build_object('rel', t.tgrelid::regclass::text, 'name', t.tgname, 'enabled', t.tgenabled, 'func', t.tgfoid::regprocedure::text, 'def', pg_get_triggerdef(t.oid)) order by t.tgrelid::regclass::text, t.tgname)
            from pg_trigger t join pg_class c on c.oid = t.tgrelid join pg_namespace n on n.oid = c.relnamespace where not t.tgisinternal and n.nspname in ('public','auth','storage')),
 'event_triggers', (select json_agg(json_build_object('n', e.evtname, 'e', e.evtevent, 'enabled', e.evtenabled, 'tags', e.evttags, 'owner', pg_get_userbyid(e.evtowner),
            'f', e.evtfoid::regprocedure::text, 'f_secdef', p.prosecdef, 'f_owner', pg_get_userbyid(p.proowner), 'f_md5', md5(pg_get_functiondef(e.evtfoid))) order by e.evtname)
            from pg_event_trigger e join pg_proc p on p.oid = e.evtfoid),
 'constraints', (select json_agg(json_build_object('rel', conrelid::regclass::text, 'name', conname, 'type', contype, 'valid', convalidated, 'def', pg_get_constraintdef(oid)) order by conrelid::regclass::text, conname)
            from pg_constraint where connamespace = 'public'::regnamespace),
 'indexes', (select json_agg(json_build_object('idx', indexrelid::regclass::text, 'def', pg_get_indexdef(indexrelid)) order by indexrelid::regclass::text)
            from pg_index i join pg_class c on c.oid = i.indrelid join pg_namespace n on n.oid = c.relnamespace where n.nspname = 'public'),
 'rules', (select json_agg(json_build_object('t', tablename, 'r', rulename, 'def', definition) order by tablename, rulename) from pg_rules where schemaname = 'public'),
 'schemas', (select json_agg(json_build_object('ns', nspname, 'owner', pg_get_userbyid(nspowner),
            'acl', (select json_agg(json_build_object('grantee', case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end, 'priv', x.privilege_type)
                    order by case x.grantee when 0 then 'PUBLIC' else pg_get_userbyid(x.grantee) end, x.privilege_type) from aclexplode(coalesce(nspacl, acldefault('n', nspowner))) x))
            order by nspname) from pg_namespace where nspname not like 'pg_toast%' and nspname not like 'pg_temp%'),
 'extensions', (select json_agg(json_build_object('ext', extname, 'v', extversion, 'ns', extnamespace::regnamespace::text, 'owner', pg_get_userbyid(extowner)) order by extname) from pg_extension),
 'publications', (select json_agg(json_build_object('pub', pubname, 'rel', schemaname || '.' || tablename) order by pubname, schemaname, tablename) from pg_publication_tables),
 'roles', (select json_agg(json_build_object('r', rolname, 'super', rolsuper, 'inherit', rolinherit, 'bypass', rolbypassrls, 'login', rolcanlogin, 'createrole', rolcreaterole) order by rolname)
            from pg_roles where rolname in ('anon','authenticated','authenticator','service_role','postgres','supabase_admin','supabase_auth_admin','pgbouncer','supabase_storage_admin')),
 'role_settings', (select json_agg(json_build_object('role', pg_get_userbyid(s.setrole), 'db', s.setdatabase, 'config', s.setconfig) order by pg_get_userbyid(s.setrole))
            from pg_db_role_setting s where pg_get_userbyid(s.setrole) in ('authenticator','anon','authenticated','service_role','postgres')),
 'role_members', (select json_agg(json_build_object('role', pg_get_userbyid(roleid), 'member', pg_get_userbyid(member), 'admin', admin_option, 'inherit', inherit_option, 'set', set_option)
            order by pg_get_userbyid(roleid), pg_get_userbyid(member)) from pg_auth_members),
 'effective_membership_table_privs', (select json_agg(json_build_object('r', r, 'priv', pv, 'tbl', has_table_privilege(r, 'public.workspace_members', pv)) order by r, pv)
            from unnest(array['anon','authenticated','authenticator']) r
            cross join unnest(array['SELECT','INSERT','UPDATE','DELETE','TRUNCATE','REFERENCES','TRIGGER','MAINTAIN']) pv),
 'effective_membership_column_privs', (select json_agg(json_build_object('r', r, 'priv', pv, 'any_col', has_any_column_privilege(r, 'public.workspace_members', pv),
            'cols', (select json_object_agg(a.attname, has_column_privilege(r, 'public.workspace_members', a.attname, pv) order by a.attnum)
                     from pg_attribute a where a.attrelid = 'public.workspace_members'::regclass and a.attnum > 0 and not a.attisdropped)) order by r, pv)
            from unnest(array['anon','authenticated','authenticator']) r
            cross join unnest(array['SELECT','INSERT','UPDATE','REFERENCES']) pv),
 'helper_execute', (select json_agg(json_build_object('sig', s, 'r', r, 'exec', has_function_privilege(r, s, 'EXECUTE'),
            'proacl', (select p.proacl::text from pg_proc p where p.oid = to_regprocedure(s))) order by s, r)
            from unnest(array['public.is_workspace_admin(uuid)','public.can_write_workspace(uuid)','public.current_workspaces()']) s
            cross join unnest(array['anon','authenticated']) r),
 'schema_public_privs', (select json_agg(json_build_object('r', r, 'usage', has_schema_privilege(r, 'public', 'USAGE'), 'create', has_schema_privilege(r, 'public', 'CREATE')) order by r)
            from unnest(array['anon','authenticated']) r),
 'default_acl', (select json_agg(json_build_object('role', pg_get_userbyid(defaclrole), 'ns', defaclnamespace::regnamespace::text, 'type', defaclobjtype, 'acl', defaclacl::text)
            order by pg_get_userbyid(defaclrole), defaclnamespace::regnamespace::text, defaclobjtype) from pg_default_acl)
) as catalog;
```

Event-trigger bodies and the routines they call are saved in full separately (`APP/tests/security/sql/event-trigger-bodies.sql`: `select e.evtname, pg_get_functiondef(e.evtfoid) from pg_event_trigger e`, then `pg_get_functiondef` for every routine name those bodies reference, resolved through `to_regprocedure` or `pg_proc` name lookup, recursively until no new name appears; the resolved list is the `called_routines` section of `EV/phase04/event-triggers.md`). Run on PROD and BR, save raw results, then `node scripts/security/diff-catalog.mjs --a EV/phase04/catalog-prod.json --b EV/phase04/catalog-branch.json --out EV/phase04/catalog-diff.md`. Expected difference: none in schema and privileges. The seed removal changes rows, not catalog. Any catalog difference (including provider default grants, `default_acl`, schema ACLs, extension versions, event triggers, role settings) is listed and explained, or it fails AC-1. The PostgREST exposed schemas are read from `role_settings` (`pgrst.db_schemas` on `authenticator`, when the provider stores it there) and, if absent, from the Management API `postgrest` config (phase 5b route) or the dashboard API settings page, read-only; the value is part of E-PARITY.

**Privilege inquiry rule (PR2-18).** Table privileges are enumerated only with `has_table_privilege` (SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER, MAINTAIN); column privileges only with `has_any_column_privilege` or `has_column_privilege`, and only for SELECT, INSERT, UPDATE and REFERENCES, which are the only privileges PostgreSQL accepts there. Neither column function is ever called with DELETE (the round 2 query did, which makes the whole capture error). The same split applies to every derived privilege matrix in this plan: T4.9, `recovery-matrix.sql`, `state-classify.sql`, the candidate's Q2 and Q3 (which call the column functions only with INSERT and UPDATE) and the recovery postconditions. **Complete capture requirement.** A catalog capture counts only if the call succeeded, returned exactly one row whose every top-level key is present (a JSON null only where the object class is empty, which `diff-catalog.mjs` reports), and was saved with its SHA-256 and database `now()`; an errored, empty or truncated capture is retaken and never used. E-PARITY, and with it the S1 exit and S2 entry, require successful complete captures on both PROD and BR.

3. 27-versus-26 reconciliation (`followup-contract-r1.md` §1 says 27 public tables but names 26; `row-counts.json` has 27 keys because it includes `auth.users`; `policies.json` and `grants.json` both cover 26 tables). On PROD, read-only:

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"ibarpcoigmpnicljeyzu","query":"select now() as queried_at, c.relkind, count(*) as n, json_agg(c.relname order by c.relname) as names from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='public' and c.relkind in ('r','p','v','m','f') group by c.relkind order by c.relkind;"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"ibarpcoigmpnicljeyzu","query":"select now() as queried_at, count(*) as n, json_agg(table_name order by table_name) as names from information_schema.tables where table_schema='public' and table_type='BASE TABLE';"})
```

The reconciled inventory (expected 26 public base tables plus `auth.users` = 27 fingerprint targets; unknown until run) is written to `EV/phase04/table-inventory.md` with the exact source of the earlier "27" and becomes the fixed target list for the AC-10 fingerprint. Any view, materialized view or foreign table in `public` is listed separately because PostgREST exposes views (alternate path input to phase 6).

**Files.** New: `APP/scripts/security/compare-ledgers.mjs`, `APP/scripts/security/diff-catalog.mjs`, `APP/scripts/security/p04-ledgers.sh`, `APP/tests/security/sql/catalog-fingerprint.sql`, `APP/tests/security/sql/event-trigger-bodies.sql`. EV: `ledger-prod.json`, `ledger-branch.json`, `ledger-prod-full.json`, `ledger-branch-full.json`, `ledger-compare.md`, `catalog-prod.json`, `catalog-branch.json` (E-PARITY), `catalog-diff.md`, `event-triggers.md`, `table-inventory.md`.
**ACs served.** AC-1, AC-10 (target list), AC-11 (event-trigger review input), C B.6.
**Exit evidence.** `ledger-compare.md` exit 0 with 19 equal versions, equal `stmt_sha256`, none later than `20260714163421`; successful complete catalog captures on PROD and BR (the privilege inquiry rule above) and `catalog-diff.md` with zero unexplained differences; event-trigger bodies and called routines saved; inventory with the count resolved.
**Owner, model.** Claude, Opus medium (`model: "opus"`).
**Gate.** A; Codex reviews the evidence at the security pass.
**Blocked by.** BR halves wait for phase 3c. The PROD halves are single read-only SELECT statements, $0, and can run before creation.

### Phase 5. Synthetic fixtures, isolated Auth settings and the vulnerable baseline (D §4.5, C AC-1, C B.6, PACKET 06 §6.9)

**Goal.** Seed every principal combination of 06 §6.9 on BR through real Supabase Auth where the contract asks for real behavior, record the fixture manifest, and reproduce F1 before the candidate exists on BR, with dedicated principals for every destructive or consuming case.

**5a. Identity manifest (Sonnet writes the data file).** `APP/tests/security/fixtures/manifest.template.json` lists, per fixture: id, email pattern, intended memberships, creation path, consuming stage. Email form `test-claude+<RUN>-<id>@example.com` (standing requests; `example.com` never delivers), always with the RUN in force at creation. Ids:

| Fixture id | Creation path | Memberships after seeding |
|---|---|---|
| `own-a` | Auth sign-up, `shop_name` "Alpha Test Cabinets" | owner W-A (bootstrap) |
| `adm-a`, `mem-a`, `view-a` | invite from `own-a` through REST, then Auth sign-up | admin, member, viewer in W-A (invite consumption) |
| `own-b` | Auth sign-up, "Bravo Test Millwork" | owner W-B |
| `dual` | invite W-A member (from `own-a`) and W-B admin (from `own-b`), then sign-up | member W-A, admin W-B |
| `out` | Auth sign-up, then its bootstrap workspace W-OUT is recorded (it is not a membership in W-A, W-B or W-E) | owner W-OUT only |
| `inv-exist` | Auth sign-up, "Echo Test Shop" (W-E, empty) | owner W-E; pending invite to W-A as viewer created afterwards |
| `inv-new` | no account at seeding; invites to W-A (member) and W-B (admin) | none until AC-6 |
| `squat` | signs up with `inv-new`'s address in the squat variant only | per AC-6 |
| `plat` | Auth sign-up with the `plat` allowlist address | own workspace only |
| `plat-mixed` | Auth sign-up with the lower-case form of the mixed-case allowlist entry | own workspace only |
| `plat-ghost` | allowlist row exists with no user; signs up during AC-9 | per AC-9 |
| `fresh-*` | Auth sign-up per test that needs a fresh target user (AC-2 fresh pairs) | own workspace only |
| `atk-owner`, `atk-admin`, `atk-member`, `atk-viewer` | Auth sign-up; one dedicated fresh outsider per F1 role variant (baseline S5 and candidate S9 use separate instances, `-b` and `-c` suffixes) | own bootstrap workspace only |
| `atk-rep-b`, `atk-rep-c` | Auth sign-up; outsider used only for the `return=representation` characterization | own bootstrap workspace only |
| `adm-a2` | invite W-A admin, sign-up; target of admin-on-admin role changes | admin W-A |
| `adm-sd` | invite W-A admin, sign-up; performs self-demotion (consumed; restored in S6) | admin W-A |
| `del-1` to `del-6` | invite W-A member, sign-up; targets of authorized DELETE cases | member W-A |
| `race-mem-1` to `race-mem-10` | invite W-A member, sign-up; AC-13 same-key race (self-insert against admin deletion) | member W-A |
| `race-adm-1` to `race-adm-5` | invite W-A admin, sign-up; AC-13 REST admin variant T13.4b (supplementary ordering evidence) | admin W-A |
| `race-adm-sql-1` to `race-adm-sql-6` | invite W-A admin, sign-up; AC-13 controlled-ordering cases T13.4c (three per ordering; consumed) | admin W-A |
| `race-out-1` to `race-out-5` | Auth sign-up; outsiders for T13.4a | own bootstrap workspace only |
| `del-race-1` to `del-race-5` | invite W-A member, sign-up; targets of own-a's delete in T13.4a | member W-A |
| `inv-new2` | no account at seeding; invite to W-A (member); signs up in the `ac02` suite setup (removes the round 1 dependency of T2.9 on AC-6) | member W-A after its own sign-up |
| `plat-ghost2` | allowlist row only; signs up in the `ac02` suite setup (removes the round 1 dependency of T2.12 on AC-9) | own workspace only |
| `plat-b`, `plat-mixed-b` | Auth sign-up with the `plat-b` address and with the lower-case form of the mixed-case `-b` allowlist entry (RUN1 only) | own workspace only; AC-9 baseline cases T9.1b and T9.1c in S5 (PR2-20) |
| `plat-ghost-b` | allowlist row only; signs up during the S5 baseline case T9.4b (RUN1 only) | consumed in S5; its Auth user and bootstrap workspace are removed in S6, its allowlist row stays |

`out`, `plat`, every `atk-*` and every uninvited sign-up necessarily own a bootstrap workspace (production behavior). Under the RQ-3 ruling, outsider and platform principals may own their bootstrap workspaces while remaining outsiders to W-A, W-B and W-E: the manifest records each bootstrap workspace id per principal, and every outsider-type test first asserts by privileged read that the principal has no membership row in W-A, W-B or W-E (`assertNotMember(principal, [W-A, W-B, W-E])` in `_verify.ts`), recording the result with the test.

Operational rows for W-A and W-B (2 clients, 3 projects, gates, checklist items, tasks, 1 message, 2 activity rows, 1 PO, 1 invoice, 1 material, 1 cut-list item, 1 schedule event, 1 job template with 2 items) are inserted by privileged setup SQL on BR (`APP/tests/security/fixtures/operational-seed.sql`, executed with `execute_sql` on `<BRANCH_REF>` only), referencing workspace ids read from the manifest. Column lists are read from `information_schema.columns` first so the seed matches the replayed schema. Seeded W-A and W-B also get one synthetic `shop_database` prospect and one email campaign row for AC-9's "seeded campaign/prospect" cases (branch only).

**5b. Auth configuration route and settings on BR (API first).** Route order, decided by the 3a step 6 probe and recorded in `EV/phase05/auth-route.md`:

1. **Management API through the CLI's existing login** (no new credential): script `APP/scripts/security/p05-auth-config.sh <ref> get|patch <json-file>` builds a curl header file (mode 600) from the CLI's stored access token (read from the CLI's token store by blind relay, verified by prefix `sbp_` and length, never printed), calls `GET https://api.supabase.com/v1/projects/<ref>/config/auth`, and pipes the response through `jq` with an explicit allowlist of non-secret keys (`site_url`, `uri_allow_list`, `disable_signup`, `external_email_enabled`, `mailer_autoconfirm`, `mailer_secure_email_change_enabled`, `password_min_length`, `security_captcha_enabled`, `jwt_exp`, `rate_limit_*`, `hook_*_enabled`, `hook_*_uri` with the URI host only, `external_*_enabled`, and `smtp_host` reduced to a boolean `custom_smtp`) before anything is written to disk. `patch` refuses unless `<ref>` equals the ref in `~/.secrets/cabinetshop-io/sec-r1/url` and differs from `ibarpcoigmpnicljeyzu`, and sends only the keys being changed. `get` on PROD is the Q1 read (read-only).
2. If the token store is not reachable without a prompt to Frank, the branch's Authentication pages in Frank's Chrome through the extension (read-only for PROD; branch-only toggles), recording the same keys.
3. If neither route works, the steps that need Auth configuration block; a Needs-from-Frank line is written only after both probes are recorded.

Recorded on BR before and after every change: email confirmation, autoconfirm, minimum password length, rate limits, Site URL, SMTP (default or custom), hooks. Seeding runs with confirmation off (`mailer_autoconfirm: true`, branch only) so fixtures get sessions.

**5b-ii. AC-6 confirmation-on configuration (coverage gap removed).** Run in stage S9 only, in this order:

1. Read-only check first: the branch Auth config (route above) and `search_docs` for "default SMTP restrictions", "email address not authorized", "send email hook", "auth hooks postgres function". Record whether the default mailer restricts recipients to the organization's team members and whether a Postgres-function Send Email hook is supported on the branch.
2. Set `mailer_autoconfirm: false` on BR and attempt one public `signUp` with a fresh invited synthetic `example.com` address. Record exactly: HTTP status, error code and message, whether an `auth.users` row exists afterwards (privileged read), whether a membership row exists, whether the invite was consumed. This record is kept as observed behavior whether or not it succeeds.
3. If the mailer refused the address, configure the supported isolated alternative that keeps the public sign-up path and delivers no mail: a **Send Email Auth hook pointing at a branch-only Postgres function** `sec_r1_test.sink_send_email(event jsonb) returns jsonb` that returns `'{}'::jsonb` and writes nothing, created in a separate schema `sec_r1_test` with `grant usage on schema sec_r1_test to supabase_auth_admin; grant execute on function sec_r1_test.sink_send_email(jsonb) to supabase_auth_admin; revoke execute on function sec_r1_test.sink_send_email(jsonb) from public, anon, authenticated;` (script `APP/tests/security/sql/ac06-send-email-sink.sql`, branch only, SHA-256 recorded), enabled through the 5b route. The catalog captures exclude `sec_r1_test` only while it exists; after the AC-6 confirmation-on cases the hook is disabled, the schema dropped, and the catalog fingerprint re-taken and compared to E1 (must be equal). Then repeat step 2's sign-up with fresh addresses and record the three AC-6 facts.
4. If the hook is not supported on the branch, the record states it, and the fallback observation is `auth.admin.generateLink({ type: "signup", email, password })` with the branch service-role key, which creates an unconfirmed user through Supabase Auth without sending mail. Because its input path differs from the public sign-up endpoint, this result is labeled "admin-generated unconfirmed user" and Codex rules in the security pass whether it satisfies AC-6's confirmation-on variant. Without either supported configuration, AC-6 (and therefore release) is blocked; no passing claim is written.
5. `mailer_autoconfirm` is restored to the seeding value afterwards, and the restored value is read back.

**5c. Seeding script.** `APP/scripts/security/seed-fixtures.mjs` (Opus), run by `APP/scripts/security/p05-seed.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"; cd "$APP"
run="${1:?RUN}"; ev="${2:?EV dir}"
d="$HOME/.secrets/cabinetshop-io/sec-r1"
lock="$d/traffic.lock"; [ -f "$lock" ] && grep -q '^mode=maintenance ' "$lock"
SEC_RUN="$run" SEC_SECRETS_DIR="$d" node scripts/security/seed-fixtures.mjs --maintenance \
  --manifest "${3:?manifest template}" --out "$d/$run/manifest.json" 2>&1 | tee "$ev/seed.log"
```

The script reads the branch URL and anon key from the secrets folder, refuses if the URL's ref is `ibarpcoigmpnicljeyzu`, generates each password into `<RUN>/<id>` (mode 600), calls `supabase.auth.signUp` in the order of 5a (owners and outsiders first; then invites created through REST with the owners' real JWTs; then invited sign-ups), paces calls (one sign-up every 3 s; a 429 waits and retries up to 5 times and is logged), records every created object in `<RUN>/created.jsonl` (table, key), and writes a manifest with ids, emails, user ids, workspace ids, bootstrap workspace ids and JWT issuer (no passwords, no tokens). A copy without emails goes to `EV/phase05/manifest.json`; with emails (all synthetic) to `EV/phase05/manifest-full.json`.

`APP/scripts/security/cleanup-fixtures.mjs` deletes by key every object in `<RUN>/created.jsonl` that is not a manifest seed object, restores consumed principals to their manifest values (privileged SQL by key, `role` only), and removes every Auth user of a named RUN (`--all <RUN>`, through `auth.admin.deleteUser(id)` with the relayed `service_role` key; memberships cascade on `user_id`, bootstrap workspaces are removed by key from the manifest). It runs only with `--maintenance` while LOCK is in `maintenance` mode (0.8), and refuses unless the URL's ref equals the value in `~/.secrets/cabinetshop-io/sec-r1/url` and differs from `ibarpcoigmpnicljeyzu`. It is the only fixture cleanup authority (S6, T23, R-BLIND, 10B).

Manifest templates, one per fixture generation: `manifest.template.json` (RUN1, the 5a table), `manifest.world.json` (RUN2: `own-a`, `adm-a`, `mem-a`, `view-a`, `own-b`, `dual`, `out`, `inv-exist` with its pending invite, `plat`, `plat-mixed`, the allowlist-only `plat-ghost`, and the operational rows), `manifest.consumable.json` (RUN3 and RUN4: fresh outsiders, invite targets with pending invites, the four attacker variants, `fresh-*` targets and one ghost-allowlist identity, each consumable by one blind run), and `manifest.cleanboot.json` (RUNCB, 10B step 6).

**5d. Manifest confirmation (M-SEED, SQL on BR).**

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"<BRANCH_REF>","query":"select now() as queried_at, json_agg(json_build_object('ws',m.workspace_id,'user',m.user_id,'role',m.role,'joined_at',m.joined_at) order by m.workspace_id, m.user_id) as memberships, (select json_agg(json_build_object('id',w.id,'owner',w.owner_id) order by w.id) from public.workspaces w) as workspaces, (select json_agg(json_build_object('ws',i.workspace_id,'role',i.role,'email_md5',md5(lower(i.email))) order by i.workspace_id, i.role) from public.workspace_invites i) as invites from public.workspace_members m;"})
```

Compared by `scripts/security/check-manifest.mjs` against the manifest's intended memberships and invites; any mismatch stops the stage. P-SEED (`fingerprint-all` and `fingerprint-keyed`) is captured immediately after M-SEED passes; it is diagnostic setup evidence and the public-table reference of R-CHECK (0.8), never an equality requirement for `auth.users`.

**5e. Vulnerable baseline (F1 reproduced, C AC-1; PR-3).** Run in stage S5 through `run-suite.sh baseline-f1 baseline tests/security/expected/baseline-f1.json`. File `APP/tests/security/ac01-baseline-f1.test.ts`. Each case below uses the same request builder as its candidate twin (T1.6a to T1.6f in phase 8), so the candidate run reissues byte-identical requests except for the principal instance and fresh ids:

1. **Minimal-return self-insert, one fresh outsider per role.** For each role in `owner`, `admin`, `member`, `viewer`, the dedicated outsider `atk-<role>-b` (no membership in W-A, asserted first) POSTs `{"workspace_id":"<W-A>","user_id":"<self>","role":"<role>"}` to `/rest/v1/workspace_members` with `Prefer: return=minimal`. Baseline expectation: HTTP 201. Then, independently of the response: (a) persistence by privileged read through the branch-only verifier (`_verify.ts`, service-role GET of that exact key) shows the row with that role; (b) helper authority by `execute_sql` running `helper-eval.sql.tmpl` for that principal shows `is_workspace_admin(W-A)` true for `owner` and `admin` and false for `member` and `viewer`, and `current_workspaces()` contains W-A for all four. (c) The row is removed by privileged SQL on BR and its absence re-read before the next role variant starts.
2. **Representation characterization, separately.** `atk-rep-b` repeats the `owner` self-insert with `Prefer: return=representation`; the status, body and PostgREST error code are recorded as a characterization of the representation path (the SELECT policy must also admit the returned row), not as the F1 reproduction. The row, if created, is verified and removed as in 1.
3. **Member inserting another user as owner is expected to fail on the old predicate too.** `mem-a` POSTs `{"workspace_id":"<W-A>","user_id":"<fresh>","role":"owner"}` (`return=minimal`). Baseline expectation: denied with `42501` "new row violates row-level security policy" (the inserted user is not the caller and `mem-a` is not an administrator); privileged read shows no row. This is a baseline control, not an F1 reproduction.

`EV/phase05/baseline-f1.log` and the vitest JSON carry each case's request, status, error code, privileged-read result and helper result. In `SEC_PHASE=candidate` the same file expects denial for cases 1 and 2 (phase 8, T1.6) and the same denial for case 3.

**Files.** New: `APP/tests/security/fixtures/manifest.template.json`, `APP/tests/security/fixtures/operational-seed.sql`, `APP/scripts/security/seed-fixtures.mjs`, `APP/scripts/security/cleanup-fixtures.mjs`, `APP/scripts/security/check-manifest.mjs`, `APP/scripts/security/p05-seed.sh`, `APP/scripts/security/p05-auth-config.sh`, `APP/tests/security/sql/ac06-send-email-sink.sql`, `APP/tests/security/ac01-baseline-f1.test.ts`, `APP/tests/security/_env.ts`, `APP/tests/security/_clients.ts`, `APP/tests/security/_verify.ts`, `APP/tests/security/expected/*.json`. EV: `phase05/auth-route.md`, `seed.log`, `manifest.json`, `manifest-full.json`, `auth-settings-branch.md`, `baseline-f1.log`, `vitest-baseline-f1.json`.
**ACs served.** AC-1, AC-2 and AC-6 setup, C B.6.
**Exit evidence.** M-SEED equal; P-SEED saved; `baseline-f1` shows the four minimal-return self-inserts succeeding with persistence and helper authority confirmed by privileged reads, each row removed before the next; the representation path characterized; the member-to-other-user control denied; branch Auth settings recorded.
**Owner, model.** Claude; Opus medium (scripts, tests; `model: "opus"`), Sonnet low (manifest template, operational seed values, record; `model: "sonnet"`).
**Gate.** A.
**Blocked by.** Phase 3d step 5 and 3e. Scripts and data files can be written before creation ($0).

### Phase 6. Candidate SQL, identity and alternate-path inventory (D §4.6, C R1 to R5, C B.1, C B.6, C B.7, C AC-11; PR-1, PR-8, PR-9, PR-14)

**Goal.** Write the forward migration with the exact predicate, grant changes and fail-closed assertions over the complete approved membership shape; prove the assertions reject drift; fix its identity (name, RAW, statements hash, transformation version, repository SHA, version rule); inventory every other path that can write memberships.

**6a. Forward candidate.** File `APP/supabase/candidates/security_r1_membership_insert_policy.sql` (kept outside `supabase/migrations/` until production assigns the version, see 6c). The INV block appears byte-identically in the precondition and postcondition blocks; `APP/tests/security/inv-identical.test.ts` (plain `npm test`, hermetic) extracts every block between `-- INV BEGIN` and `-- INV END` in the forward, inverse and recovery files and asserts they are byte-equal. All comparisons are null-safe (`is distinct from`, `not found` checks); a missing object fails. Full text:

```sql
-- security_r1_membership_insert_policy
-- CabinetShop.io security repair, release 1 (acceptance contract round 2,
-- sha256 25c7b02e61a7ce2f098e9610dd401ff612e0fb0076d26f26976ddfd8f100ac0e).
-- Payload: one policy replacement, membership grant changes, read-only assertions.
-- No INSERT, UPDATE, DELETE or TRUNCATE on any table. Assertions use IF/RAISE,
-- not ASSERT, so they cannot be disabled by plpgsql.check_asserts.
-- Marker: every statement carries SEC_R1_MARKER_<FWD_TOKEN> (fixed at drafting; part of RAW; 6c).

-- 1. Preconditions: refuse to run against anything but the reviewed baseline.
do $pre$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- SEC_R1_MARKER_<FWD_TOKEN>
  -- INV BEGIN
  -- Bound transaction-locally: this block runs inside the apply transaction (single-transaction
  -- behavior proved in S2), before and after the DDL, so the state it checks is the state the
  -- DDL commits against. It preserves every definition it checks; it changes none.
  -- I1. Exactly four policies on workspace_members, with exactly these names.
  select count(*), string_agg(polname::text, ',' order by polname) into v_n, v_txt
    from pg_policy where polrelid = 'public.workspace_members'::regclass;
  if v_n is distinct from 4 or v_txt is distinct from 'wm_delete,wm_insert,wm_select,wm_update' then
    raise exception 'INV I1: workspace_members policy set is % (count %)', coalesce(v_txt, '<none>'), v_n;
  end if;
  -- I2. Complete shape of the three policies this release does not change.
  for r in select * from (values
      ('wm_select', 'r', '(workspace_id IN ( SELECT current_workspaces() AS current_workspaces))', null::text),
      ('wm_update', 'w', '(is_workspace_admin(workspace_id) AND (role <> ''owner''::text))',
                         '(is_workspace_admin(workspace_id) AND (role = ANY (ARRAY[''admin''::text, ''member''::text, ''viewer''::text])))'),
      ('wm_delete', 'd', '(is_workspace_admin(workspace_id) AND (role <> ''owner''::text))', null::text)
    ) as e(name, cmd, qual, wc)
  loop
    select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
      into v_cmd, v_perm, v_roles, v_qual, v_wc
      from pg_policy p where p.polrelid = 'public.workspace_members'::regclass and p.polname = r.name;
    if not found or v_cmd is distinct from r.cmd or v_perm is distinct from true or v_roles is distinct from array[0::oid]
       or v_qual is distinct from r.qual or v_wc is distinct from r.wc then
      raise exception 'INV I2: policy % shape changed (cmd=% permissive=% roles=% qual=% with_check=%)', r.name, v_cmd, v_perm, v_roles, v_qual, v_wc;
    end if;
  end loop;
  -- I3. Authorization helpers, owner protection, bootstrap and invitation functions:
  --     definition, owner, security mode, config.
  for r in select * from (values
      ('public.is_workspace_admin(uuid)',    '0f17f975e6dd43365afdad3e107a0c7c', 'postgres', true,  '{search_path=public}'),
      ('public.can_write_workspace(uuid)',   '3ec4537dadbf08003e1a63c5205c3035', 'postgres', true,  '{search_path=public}'),
      ('public.current_workspaces()',        '0895a3e8a21916b87f66edd1d589607e', 'postgres', true,  null::text),
      ('public.protect_workspace_columns()', '9b684f86900879f9bd7479099c421a95', 'postgres', false, null::text),
      ('public.add_owner_as_member()',       '67c1a98196cf809ef45a5eb28e56159a', 'postgres', true,  null::text),
      ('public.handle_new_user()',           'a82642fdb45c5497c9c8cc5fbf94c023', 'postgres', true,  '{search_path=public}'),
      ('auth.uid()',                         '<MD5_AUTH_UID>', '<AUTH_UID_OWNER>', <AUTH_UID_SECDEF>, <AUTH_UID_CONFIG>)
    ) as e(sig, md5, owner, secdef, cfg)
  loop
    select md5(pg_get_functiondef(p.oid)), p.prosecdef, pg_get_userbyid(p.proowner), p.proconfig::text
      into v_md5, v_secdef, v_owner, v_cfg
      from pg_proc p where p.oid = to_regprocedure(r.sig);
    if not found or v_md5 is distinct from r.md5 or v_secdef is distinct from r.secdef
       or v_owner is distinct from r.owner or v_cfg is distinct from r.cfg then
      raise exception 'INV I3: function % changed (md5=% secdef=% owner=% config=%)', r.sig, v_md5, v_secdef, v_owner, v_cfg;
    end if;
  end loop;
  -- I4. Named bootstrap, invitation and owner-protection triggers: present, enabled ('O'), exact definition.
  for r in select * from (values
      ('public.workspaces', 'trg_add_owner_member', 'CREATE TRIGGER trg_add_owner_member AFTER INSERT ON public.workspaces FOR EACH ROW EXECUTE FUNCTION add_owner_as_member()'),
      ('public.workspaces', 'trg_protect_workspace_columns', 'CREATE TRIGGER trg_protect_workspace_columns BEFORE UPDATE ON public.workspaces FOR EACH ROW EXECUTE FUNCTION protect_workspace_columns()'),
      ('auth.users', 'on_auth_user_created', 'CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION handle_new_user()')
    ) as e(rel, name, def)
  loop
    select t.tgenabled::text, pg_get_triggerdef(t.oid) into v_en, v_def
      from pg_trigger t where t.tgrelid = to_regclass(r.rel) and t.tgname = r.name and not t.tgisinternal;
    if not found or v_en is distinct from 'O' or v_def is distinct from r.def then
      raise exception 'INV I4: trigger % on % changed (enabled=% def=%)', r.name, r.rel, v_en, v_def;
    end if;
  end loop;
  -- I5. RLS flags and ownership of the membership and workspace tables.
  for r in select * from (values ('public.workspace_members'), ('public.workspaces')) as e(rel) loop
    select c.relrowsecurity, c.relforcerowsecurity, pg_get_userbyid(c.relowner) into v_rls, v_frc, v_owner
      from pg_class c where c.oid = to_regclass(r.rel);
    if not found or v_rls is distinct from true or v_frc is distinct from false or v_owner is distinct from 'postgres' then
      raise exception 'INV I5: % rls=% force=% owner=%', r.rel, v_rls, v_frc, v_owner;
    end if;
  end loop;
  -- I6. Effective role attributes: application roles are neither superuser nor BYPASSRLS, cannot reach
  --     such a role through membership, and the bootstrap owner keeps BYPASSRLS (C R5).
  if exists (select 1 from pg_roles where rolname in ('anon', 'authenticated') and (rolsuper or rolbypassrls))
     or (select count(*) from pg_roles where rolname in ('anon', 'authenticated')) is distinct from 2
     or exists (select 1 from pg_roles x where (x.rolsuper or x.rolbypassrls) and x.rolname not in ('anon', 'authenticated')
                  and (pg_has_role('anon', x.oid, 'MEMBER') or pg_has_role('authenticated', x.oid, 'MEMBER')))
     or (select rolbypassrls from pg_roles where rolname = 'postgres') is distinct from true then
    raise exception 'INV I6: role attributes or role-membership paths changed';
  end if;
  -- I7. Complete trigger sets on the bootstrap, invitation and membership write paths: the exact set
  --     of non-internal trigger names with their tgenabled values. An added, removed, renamed,
  --     disabled or re-enabled trigger fails (an extra BEFORE INSERT trigger on workspace_members
  --     could suppress bootstrap while the named triggers stay intact).
  for r in select * from (values
      ('public.workspace_members', ''),
      ('public.workspace_invites', ''),
      ('public.workspaces',        'trg_add_owner_member=O,trg_protect_workspace_columns=O'),
      ('auth.users',               'on_auth_user_created=O')
    ) as e(rel, expected)
  loop
    if to_regclass(r.rel) is null then
      raise exception 'INV I7: relation % missing', r.rel;
    end if;
    select coalesce(string_agg(t.tgname::text || '=' || t.tgenabled::text, ',' order by t.tgname), '') into v_txt
      from pg_trigger t where t.tgrelid = to_regclass(r.rel) and not t.tgisinternal;
    if v_txt is distinct from r.expected then
      raise exception 'INV I7: trigger set on % is [%], expected [%]', r.rel, v_txt, r.expected;
    end if;
  end loop;
  -- I8. Effective EXECUTE on the three authorization helpers for anon and authenticated, and their ACL text
  --     (function-definition hashes do not cover ACLs).
  for r in select * from (values
      ('public.is_workspace_admin(uuid)',  '<PROACL_IS_WORKSPACE_ADMIN>'),
      ('public.can_write_workspace(uuid)', '<PROACL_CAN_WRITE_WORKSPACE>'),
      ('public.current_workspaces()',      '<PROACL_CURRENT_WORKSPACES>')
    ) as e(sig, acl)
  loop
    select p.proacl::text into v_txt from pg_proc p where p.oid = to_regprocedure(r.sig);
    if not found then
      raise exception 'INV I8: helper % missing', r.sig;
    end if;
    if has_function_privilege('anon', to_regprocedure(r.sig), 'EXECUTE') is not true
       or has_function_privilege('authenticated', to_regprocedure(r.sig), 'EXECUTE') is not true
       or v_txt is distinct from r.acl then
      raise exception 'INV I8: helper % execute permission or ACL changed (acl=%)', r.sig, v_txt;
    end if;
  end loop;
  -- I9. Schema public: USAGE kept and CREATE absent for anon and authenticated.
  if has_schema_privilege('anon', 'public', 'USAGE') is not true
     or has_schema_privilege('authenticated', 'public', 'USAGE') is not true
     or has_schema_privilege('anon', 'public', 'CREATE') is not false
     or has_schema_privilege('authenticated', 'public', 'CREATE') is not false then
    raise exception 'INV I9: schema public privileges changed for anon or authenticated';
  end if;
  -- I10. Exactly four workspaces policies with their complete shape. ws_update checks
  --      is_workspace_admin(id) on both sides and does not itself freeze owner_id; I4 and I7
  --      bind the trigger that does.
  select count(*), string_agg(polname::text, ',' order by polname) into v_n, v_txt
    from pg_policy where polrelid = 'public.workspaces'::regclass;
  if v_n is distinct from 4 or v_txt is distinct from 'ws_delete,ws_insert,ws_select,ws_update' then
    raise exception 'INV I10: workspaces policy set is % (count %)', coalesce(v_txt, '<none>'), v_n;
  end if;
  for r in select * from (values
      ('ws_delete', 'd', '(owner_id = auth.uid())'::text, null::text),
      ('ws_insert', 'a', null::text, '(owner_id = auth.uid())'::text),
      ('ws_select', 'r', '(id IN ( SELECT current_workspaces() AS current_workspaces))'::text, null::text),
      ('ws_update', 'w', 'is_workspace_admin(id)'::text, 'is_workspace_admin(id)'::text)
    ) as e(name, cmd, qual, wc)
  loop
    select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
      into v_cmd, v_perm, v_roles, v_qual, v_wc
      from pg_policy p where p.polrelid = 'public.workspaces'::regclass and p.polname = r.name;
    if not found or v_cmd is distinct from r.cmd or v_perm is distinct from true or v_roles is distinct from array[0::oid]
       or v_qual is distinct from r.qual or v_wc is distinct from r.wc then
      raise exception 'INV I10: policy % shape changed (cmd=% permissive=% roles=% qual=% with_check=%)', r.name, v_cmd, v_perm, v_roles, v_qual, v_wc;
    end if;
  end loop;
  -- INV END

  -- P1. wm_insert is the complete release-1 baseline shape.
  select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
    into v_cmd, v_perm, v_roles, v_qual, v_wc
    from pg_policy p where p.polrelid = 'public.workspace_members'::regclass and p.polname = 'wm_insert';
  if not found or v_cmd is distinct from 'a' or v_perm is distinct from true or v_roles is distinct from array[0::oid]
     or v_qual is not null or v_wc is distinct from '((user_id = auth.uid()) OR is_workspace_admin(workspace_id))' then
    raise exception 'precondition failed: wm_insert is not the release-1 baseline (cmd=% perm=% roles=% qual=% wc=%)', v_cmd, v_perm, v_roles, v_qual, v_wc;
  end if;
  -- P2. Baseline membership grants.
  if not has_table_privilege('anon', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('anon', 'public.workspace_members', 'UPDATE')
     or not has_table_privilege('anon', 'public.workspace_members', 'DELETE')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'UPDATE') then
    raise exception 'precondition failed: membership grants differ from the release-1 baseline';
  end if;
end
$pre$;

-- 2. R1 and R2: direct INSERT requires existing owner/admin authority in the target
--    workspace and can only create admin, member or viewer rows.
drop policy /* SEC_R1_MARKER_<FWD_TOKEN> */ wm_insert on public.workspace_members;
create policy /* SEC_R1_MARKER_<FWD_TOKEN> */ wm_insert on public.workspace_members
  for insert
  with check (is_workspace_admin(workspace_id) and role in ('admin', 'member', 'viewer'));

-- 3. C B.1 and C2: anon loses INSERT, UPDATE and DELETE on workspace_members. It keeps SELECT;
--    its TRUNCATE, REFERENCES, TRIGGER and MAINTAIN privileges are unchanged in release 1 (RQ-1 ruling).
revoke /* SEC_R1_MARKER_<FWD_TOKEN> */ insert, update, delete on public.workspace_members from anon;

-- 4. R3: application UPDATE is limited to the role column.
--    The table-level revoke also removes any column-level UPDATE grants.
revoke /* SEC_R1_MARKER_<FWD_TOKEN> */ update on public.workspace_members from anon, authenticated;
grant /* SEC_R1_MARKER_<FWD_TOKEN> */ update (role) on public.workspace_members to authenticated;

-- 5. Postconditions (read-only). Any failure aborts the migration.
do $post$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- SEC_R1_MARKER_<FWD_TOKEN>
  -- INV BEGIN
  -- (byte-identical copy of the precondition INV block, I1 to I10)
  -- INV END

  -- Q1. wm_insert is the complete candidate shape.
  select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
    into v_cmd, v_perm, v_roles, v_qual, v_wc
    from pg_policy p where p.polrelid = 'public.workspace_members'::regclass and p.polname = 'wm_insert';
  if not found or v_cmd is distinct from 'a' or v_perm is distinct from true or v_roles is distinct from array[0::oid]
     or v_qual is not null
     or v_wc is distinct from '(is_workspace_admin(workspace_id) AND (role = ANY (ARRAY[''admin''::text, ''member''::text, ''viewer''::text])))' then
    raise exception 'postcondition: wm_insert shape is cmd=% perm=% roles=% qual=% wc=%', v_cmd, v_perm, v_roles, v_qual, v_wc;
  end if;

  -- Q2. anon: no effective INSERT, UPDATE or DELETE at table or column level; SELECT kept.
  if has_table_privilege('anon', 'public.workspace_members', 'INSERT')
     or has_table_privilege('anon', 'public.workspace_members', 'UPDATE')
     or has_table_privilege('anon', 'public.workspace_members', 'DELETE')
     or has_any_column_privilege('anon', 'public.workspace_members', 'INSERT')
     or has_any_column_privilege('anon', 'public.workspace_members', 'UPDATE')
     or not has_table_privilege('anon', 'public.workspace_members', 'SELECT') then
    raise exception 'postcondition: anon effective privileges wrong';
  end if;

  -- Q3. authenticated: SELECT, INSERT, DELETE kept; UPDATE on role only.
  if not has_table_privilege('authenticated', 'public.workspace_members', 'SELECT')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'DELETE')
     or has_table_privilege('authenticated', 'public.workspace_members', 'UPDATE')
     or not has_column_privilege('authenticated', 'public.workspace_members', 'role', 'UPDATE') then
    raise exception 'postcondition: authenticated effective privileges wrong';
  end if;
  for r in select attname from pg_attribute
            where attrelid = 'public.workspace_members'::regclass and attnum > 0 and not attisdropped and attname <> 'role'
  loop
    if has_column_privilege('authenticated', 'public.workspace_members', r.attname, 'UPDATE')
       or has_column_privilege('anon', 'public.workspace_members', r.attname, 'UPDATE') then
      raise exception 'postcondition: UPDATE still effective on column %', r.attname;
    end if;
  end loop;

  -- Q4. No PUBLIC grant at table or column level; the only column grant is authenticated UPDATE(role).
  if exists (select 1 from pg_class c, aclexplode(c.relacl) a where c.oid = 'public.workspace_members'::regclass and a.grantee = 0) then
    raise exception 'postcondition: PUBLIC holds a table privilege on workspace_members';
  end if;
  if exists (select 1 from pg_attribute t, aclexplode(t.attacl) a
              where t.attrelid = 'public.workspace_members'::regclass and t.attnum > 0
                and not (t.attname = 'role' and pg_get_userbyid(a.grantee) = 'authenticated' and a.privilege_type = 'UPDATE')) then
    raise exception 'postcondition: unexpected column-level grant on workspace_members';
  end if;
end
$post$;
```

In the file itself the postcondition INV block is the full text of I1 to I10, not the placeholder comment shown above (the plan prints it once to keep the plan readable; `inv-identical.test.ts` enforces equality, and the frozen file is what is hashed and reviewed).

Notes binding the text:

- **Pre-freeze placeholder gate (ruling (b)).** `<MD5_AUTH_UID>`, `<AUTH_UID_OWNER>`, `<AUTH_UID_SECDEF>`, `<AUTH_UID_CONFIG>` and the three `<PROACL_*>` values of I8 are filled from one exact read-only PROD capture (`APP/tests/security/sql/inv-placeholders.sql`, a single SELECT: `md5(pg_get_functiondef('auth.uid()'::regprocedure))`, `pg_get_userbyid(proowner)`, `prosecdef` and `proconfig::text` for `auth.uid()`, and `proacl::text` for the three helpers), saved with its SHA-256 and database `now()`. The capture is reviewed for claim-resolution semantics (the `auth.uid()` body is saved as `EV/phase06/auth-uid-def.sql` and the claim keys it reads are listed for 7.7), compared with the same capture on BR in S1 (any difference stops freeze), substituted by `render-sql.mjs`, which fails if any `<...>` placeholder token remains in any artifact, and the substituted bytes are the bytes rehearsed in S2 and hashed as RAW. No placeholder, silently accepted mismatch, or inferred owner, configuration or ACL value survives freeze. The `<PROACL_*>` values extend the same gate to the helper ACL text that I8 binds; the effective EXECUTE results of I8 and the schema privileges of I9 are bound literally now from `live/grants.json` (anon and authenticated: EXECUTE true on every public function, USAGE on `public` true, CREATE false). The six public-function md5 values of I3 are computed from `live/functions.json` definitions (recomputed 2026-11-08; the four round 2 values matched, and `can_write_workspace` and `protect_workspace_columns` were added from the same file, with `protect_workspace_columns` SECURITY INVOKER and no `proconfig`) and re-verified on PROD read-only in phase 4 (`functions[].md5`); a mismatch stops freeze and is reported.
- **Markers (PR2-24).** Every statement of the forward, inverse and recovery artifacts carries the artifact's fixed marker inside the statement text (`/* SEC_R1_MARKER_<TOKEN> */` in each DDL statement, `-- SEC_R1_MARKER_<TOKEN>` as the first line inside each DO body), where `<TOKEN>` (`<FWD_TOKEN>`, `<INV_TOKEN>`, `<REC_TOKEN>`) is a 16-hex value generated once per artifact at drafting (`openssl rand -hex 8`) and written into the file, so it is part of RAW and identical on BR and PROD. The inverse and recovery texts below carry their markers the same way (abbreviated in this plan). The marker lets the reconciliation of 6c find a still-running original request in `pg_stat_activity.query`; S2 proves that it is visible there during an `apply_migration` call (6d).
- The expected `pg_get_expr` and `pg_get_triggerdef` renderings are the strings in `live/policies.json` and `live/triggers.json`. They are rendered under the `search_path` of the read-only connector; `apply_migration` may run under a different `search_path`, which could schema-qualify `is_workspace_admin` or the trigger functions. Stage S2 applies the draft bytes on BR and observes the actual rendering inside the migration route; if it differs, the literal is corrected and S2 is repeated with the corrected bytes before freeze (the freeze is always of the last bytes rehearsed in S2).
- No `begin`/`commit` is written in the file. Whether `apply_migration` wraps the payload in one transaction is established in S2 (6d probes); if it does not, the file gains `begin;` and `commit;`, the explicit-transaction variant is itself rehearsed in S2 (including that the provider still writes exactly one ledger row and stores the statements as observed), and Codex is told in the security-pass brief.
- **RQ-1 ruling applied.** TRUNCATE, REFERENCES, TRIGGER and MAINTAIN held by `anon` and `authenticated` on this table (`followup` §1 `relacl ... arwdDxtm`) are left for release 2. They are not harmless: TRUNCATE and REFERENCES are outside RLS protection. The ruling holds only while the completed path inventory (6f) finds no application-reachable route that exercises them (PostgREST and pg_graphql expose no TRUNCATE; no exposed function issues TRUNCATE or creates a referencing constraint or trigger as a caller-controlled action). If 6f finds such a route, work stops on that line and an explicit bounded scope amendment goes to Codex.

**6b. Static payload check (AC-11).** Script `APP/scripts/security/p06-static-scan.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
f="/Users/franklujan/Crafted & Company/Code/cabinetshop-io/supabase/candidates/security_r1_membership_insert_policy.sql"
out="${1:?EV phase06 dir}/static-scan.txt"
rc=0; grep -n -i -E '\b(insert|update|delete|truncate|copy|merge|call|execute|perform|set_config|nextval|setval|notify|lock|vacuum|analyze|refresh|cluster|reindex)\b' "$f" > "$out" || rc=$?
[ "$rc" -le 1 ]
node "/Users/franklujan/Crafted & Company/Code/cabinetshop-io/scripts/security/static-dispositions.mjs" --scan "$out" --rules tests/security/static-allowed.json
```

Every hit needs a disposition in `static-allowed.json` (expected: the words inside `revoke insert, update, delete`, `grant update (role)`, `for insert`, `'INSERT'`/`'UPDATE'`/`'DELETE'`/`'EXECUTE'`/`'USAGE'`/`'CREATE'` string arguments to privilege functions, the trigger-definition and policy-expression string literals inside INV, the `SEC_R1_MARKER` comments, comments, `raise exception` texts); `static-dispositions.mjs` exits 1 on any hit without a matching disposition. Any statement that writes a row, calls a volatile function, takes an explicit lock, or executes dynamic SQL fails the check. Functions called by the assertions are listed and all are read-only catalog or privilege functions: `pg_get_expr`, `pg_get_functiondef`, `pg_get_triggerdef`, `pg_get_userbyid`, `to_regprocedure`, `to_regclass`, `md5`, `has_table_privilege`, `has_any_column_privilege`, `has_column_privilege`, `has_function_privilege`, `has_schema_privilege`, `pg_has_role`, `aclexplode`, `string_agg`, `coalesce`, `count`. The only application function the migration references is `is_workspace_admin`, as an expression inside the new policy; the migration does not execute it.

**6c. Identity, version and the binding of submitted bytes (PR-8, RQ-2 ruling).**

- Migration name (the `name` argument to `apply_migration`): `security_r1_membership_insert_policy`.
- Version: `apply_migration` takes only `project_id`, `name` and `query` (tool definition re-read 2026-11-08); the version is provider-assigned at execution. Under the RQ-2 ruling this is accepted provided approval binds the immutable payload, the assignment rule, the target, the historical ledger, the submitted bytes and the stored representation, followed by the exact filename-only reconciliation. The assignment rule is **observed in S2 before freeze** (the draft bytes are applied to BR under the production name and the assigned version is compared with the `now()` readings taken immediately before and after the call); the observed rule is written into `EV/phase06/candidate-identity.md` before freeze. If the provider assigns anything other than a call-time UTC timestamp `YYYYMMDDHHMMSS` later than `20260714163421`, the freeze does not happen and Codex is told.
- Pass conditions after any apply (BR in S2, S8 and S10; PROD in phase 12): exactly one new ledger row relative to the capture taken immediately before the call; its `name` equals `security_r1_membership_insert_policy`; its version is greater than `20260714163421` and unique; **version window with the observed precision** (PR2-24): provider versions are second-precision `YYYYMMDDHHMMSS` (precision confirmed on the S2 rehearsal row), so with `V_ts = to_timestamp(V, 'YYYYMMDDHH24MISS')` read as UTC, `T_before` and `T_after` the database `now()` readings immediately before and after the call, and `skew` the largest database-versus-local difference measured in the same session (R9), the window is `date_trunc('second', T_before) - interval '1 second' - skew <= V_ts <= date_trunc('second', T_after) + interval '1 second' + skew`; every pre-existing row unchanged (row-level `md5(row_to_json(s)::text)` per version, compared with the pre-call capture).
- **Hashes recorded at freeze** (all in `candidate-identity.md`):
  - `RAW` = `shasum -a 256` of the candidate file bytes.
  - `TRANSFORM_V` and `TRANSFORM_SHA` = the version string and the `shasum -a 256` of `APP/scripts/security/stored-form.mjs`, the implementation of the transformation T from file text to the provider's stored `statements` array, as observed in S2 (for example: the whole file as one element, or a split per statement with comments kept or dropped).
  - `STORED` = SHA-256 of the canonical text of the complete statements array, computed locally as `stored-form.mjs --emit-jsonb-text <file>` producing exactly the PostgreSQL `to_jsonb(statements)::text` rendering of `T(file)` (a JSON array of strings in order, element boundaries preserved, a SQL NULL element rendered as JSON `null`). The same value is computed in the database by `encode(sha256(convert_to(to_jsonb(statements)::text, 'UTF8')), 'hex')`. S2 proves the local and database computations agree on the rehearsal row; if they disagree, `stored-form.mjs` is corrected, its `TRANSFORM_SHA` changes, and S2 repeats.
- Binding query (after any apply):

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql({"project_id":"<PROJECT>","query":"select now() as queried_at, version, name, array_length(statements,1) as n_statements, jsonb_array_length(to_jsonb(statements)) as n_jsonb, encode(sha256(convert_to(to_jsonb(statements)::text,'UTF8')),'hex') as stmt_sha256 from supabase_migrations.schema_migrations where name = 'security_r1_membership_insert_policy' order by version;"})
```

  The schema of `supabase_migrations.schema_migrations` is read first on BR and PROD (`select column_name, data_type from information_schema.columns where table_schema='supabase_migrations' and table_name='schema_migrations'`) so no column is assumed.
- **Submitted bytes and receipt.** Before any `apply_migration`, `emit-query.mjs` writes the exact `query` string to `EV/<phase>/sent/security_r1_membership_insert_policy.sql`; its SHA-256 must equal `RAW`. The MCP response is saved verbatim as `EV/<phase>/receipt-apply.json` with the local UTC send and receive times. Binding holds when: sent SHA = RAW; exactly one new row by the pass conditions; `stmt_sha256` = STORED; `n_statements` = `n_jsonb` = the element count predicted by T.
- **Ambiguous or timed-out response: authoritative terminal status before any classification (PR2-24).** No retry is sent until the original request's terminal status is established. "No new ledger row and baseline state" alone is not proof, because the original request may still be queued or running with uncommitted changes invisible to a reconciliation read.
  1. **Marker poll.** Every 5 seconds, a single read-only SELECT on the target: `select now() as polled_at, pid, state, xact_start, query_start, wait_event_type, wait_event from pg_stat_activity where query like '%SEC_R1_MARKER_<TOKEN>%' and pid <> pg_backend_pid()`. Visibility of other sessions' `query` text to the connector's role is established first (on BR by the S2 marker-visibility probe of 6d; on PROD by the read-only preflight check `select pg_has_role(current_user, 'pg_read_all_stats', 'MEMBER')`). If visibility is not established, every timeout is classified **hold** at once.
  2. **Still running.** If a backend with the marker is present at the end of the poll window (15 minutes from the call), the class is **hold**: no retry, no termination of that backend, read-only observation continues, and a Lane B decision is requested (on PROD: FC-2-HOLD, 7.9).
  3. **Terminal.** Once three consecutive polls return no marker backend, the read-only classification runs: the binding query, the full ledger query, and `APP/tests/security/sql/state-classify.sql` (one SELECT returning `baseline`, `candidate`, `recovery` or `other` for the policy and ACL state, with every INV sub-result). Classes: **not applied** (no new row, state `baseline`): one retry of the identical bytes is permitted, recorded, with a fresh sent file, receipt and marker poll; **applied** (one row bound as above, state `candidate`): no retry; continue with the post-apply checks; **DDL applied, ledger missing** (state `candidate`, no new row): never re-applied; the version is recorded manually in repository bookkeeping (phase 12 step 7 with the manual version `to_char(date_trunc('second', T_after) + interval '1 second', 'YYYYMMDDHH24MISS')`, labeled "manual, no provider ledger row") and in the rollout record, and any production ledger insertion is its own Lane B decision; this class exists only if the 6d transaction observation found the ledger row and the DDL in separate transactions, otherwise that state is **inconsistent**; **inconsistent** (row without candidate state, more than one row, or state `other`): no retry; on BR this blocks the stage; on PROD it is FC-5.
  4. **Ambiguous after the window.** Any result that does not fit exactly one class after the poll window (for example a marker backend that disappears while the ledger read errors) is **hold**: no retry; escalate for a Lane B decision.
- **Repository identity.** `CANDIDATE_SHA` = the commit on `security/release-1-membership-policy` that contains the frozen candidate file, the inverse, the recovery, the probes, the tests and the scripts (made in S3). After the production apply, a separate filename-only bookkeeping commit moves the file to `supabase/migrations/<V>_security_r1_membership_insert_policy.sql` with `shasum -a 256` equal to RAW (phase 12 step 7); its SHA is `BOOKKEEPING_SHA`. Both SHAs are recorded in the rollout record. Until then no repository migration filename can disagree with the ledger.

**6d. Atomicity probe files (branch only, stage S2).** Each probe is its artifact with the last `$post$` block replaced by `do $x$ begin raise exception 'probe: forced failure'; end $x$;`:

- `APP/supabase/candidates/probe_atomicity_forward.sql` (applied on the 19-version baseline);
- `APP/supabase/candidates/probe_atomicity_recovery.sql` and `APP/supabase/candidates/probe_atomicity_inverse.sql` (applied while the draft candidate is in place).

Each probe passes only if, after the expected error: (a) the catalog fingerprint equals the capture taken just before the probe (policy shape and every ACL unchanged: DDL rolled back), and (b) the full ledger query and `list_migrations` equal the pre-probe capture (no ledger row). Probe names passed to `apply_migration` are `probe_atomicity_forward_r1`, `probe_atomicity_recovery_r1`, `probe_atomicity_inverse_r1`. If any probe leaves DDL or a ledger row, the artifacts gain explicit `begin;`/`commit;`, the explicit-transaction variants are re-probed, and the branch is restored by `reset_branch` (V-RESET) before S3.

Three further S2 observations (branch only) settle the bookkeeping boundary, marker visibility and the AC-13 route (PR2-24, PR2-21):

- **Ledger row and DDL in one transaction.** Immediately after the S2 draft apply: `select (select xmin::text from supabase_migrations.schema_migrations where name = 'security_r1_membership_insert_policy') as ledger_xmin, (select xmin::text from pg_policy where polrelid = 'public.workspace_members'::regclass and polname = 'wm_insert') as policy_xmin, (select xmin::text from pg_class where oid = 'public.workspace_members'::regclass) as acl_xmin, txid_current_snapshot()::text as snap_after`, with `txid_current_snapshot()` also read immediately before the call. Equal `ledger_xmin`, `policy_xmin` and `acl_xmin` show that the provider inserts the ledger row inside the payload's transaction (atomic: the 6c "DDL applied, ledger missing" class cannot arise). Different values show separate transactions: the 6c class is then live, the rollout record states it, and the explicit `begin;`/`commit;` variant, if adopted, is observed the same way. Forced failures before COMMIT (the probes above) prove payload rollback only; this observation is the evidence for the boundary between the payload's COMMIT and the ledger insertion.
- **Marker visibility.** `APP/supabase/candidates/probe_marker_visibility.sql` (marker `SEC_R1_MARKER_<PROBE_TOKEN>` inside a DO body that runs `perform pg_sleep(8)` and then raises `probe: forced failure`, so it leaves no DDL and no ledger row) is applied through `apply_migration` as `probe_marker_visibility_r1` while a parallel `execute_sql` call polls the 6c marker query every second. Pass: the marker is seen in `pg_stat_activity.query` during the call and is gone after it, and the catalog and ledger equal the pre-probe capture. If the marker is never seen, 6c step 1 classifies every timeout as hold.
- **Branch psql route (P-PSQL).** The branch connection string is fetched by script (`SB branches get <BRANCH_ID> -o env`, piped into `~/.secrets/cabinetshop-io/sec-r1-priv/db.env`, mode 600, verified by prefix and length, never printed); `/opt/homebrew/opt/postgresql@17/bin/psql` connects through the session pooler, runs `select current_user, version()`, and disconnects. The route is used only on BR and only for the AC-13 controlled-ordering cases (T13.4c).

**6e. $0 local PostgreSQL 17 rehearsal and INV falsification (no Auth).** Script `APP/scripts/security/p06-local-rehearsal.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"
EV="${1:?EV phase06 dir}"
S="/private/tmp/claude-501/sec-r1-pg17"; rm -rf "$S"; mkdir -p "$S"
BIN=/opt/homebrew/opt/postgresql@17/bin
trap '"$BIN/pg_ctl" -D "$S/data" stop -m fast >/dev/null 2>&1 || true; rm -rf "$S"' EXIT
"$BIN/initdb" -D "$S/data" -U postgres --auth=trust >/dev/null
"$BIN/pg_ctl" -D "$S/data" -o "-p 54317 -k $S" -l "$S/log" -w start
PSQL=("$BIN/psql" -h "$S" -p 54317 -U postgres -X -v ON_ERROR_STOP=1)
"${PSQL[@]}" -c "create database r1"
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/stub-supabase.sql"
for f in "$APP"/supabase/migrations/*.sql; do
  "${PSQL[@]}" -d r1 -1 -f "$f" || { echo "historical replay failed at $f"; exit 1; }
done
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/seed-remove-local.sql"
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/rls-matrix.sql" > "$EV/local-baseline.txt"
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/canon-cases.sql" > "$EV/local-canon.txt"
bash "$APP/scripts/security/p06-inv-falsify.sh" "${PSQL[@]}" -d r1 > "$EV/local-inv-falsify.txt"
"${PSQL[@]}" -d r1 -1 -f "$APP/supabase/candidates/security_r1_membership_insert_policy.sql" > "$EV/local-apply.txt"
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/rls-matrix.sql" > "$EV/local-candidate.txt"
"${PSQL[@]}" -d r1 -1 -f "$APP/supabase/candidates/security_r1_recovery_safe.sql" > "$EV/local-recovery.txt"
"${PSQL[@]}" -d r1 -f "$APP/tests/security/local/rls-matrix.sql" > "$EV/local-recovery-matrix.txt"
node "$APP/scripts/security/check-local-matrix.mjs" --baseline "$EV/local-baseline.txt" --candidate "$EV/local-candidate.txt" --recovery "$EV/local-recovery-matrix.txt"
```

`stub-supabase.sql` creates roles `anon`, `authenticated` (NOLOGIN, INHERIT), `service_role` (BYPASSRLS), `authenticator` (LOGIN, NOINHERIT, member of the three with SET), schema `auth` with a minimal `auth.users(id uuid primary key, email text, raw_user_meta_data jsonb, created_at timestamptz default now(), email_confirmed_at timestamptz)`, `auth.uid()` and `auth.jwt()` copied from the definitions read from PROD (read-only, saved to `EV/phase06/auth-uid-def.sql`), and `alter default privileges in schema public grant all on tables to anon, authenticated, service_role` (plus functions and sequences) to imitate the provider defaults. Because a stub `auth.uid()` has a different md5, the local run substitutes the local md5 for `<MD5_AUTH_UID>` in a local-only copy, and that substitution is the only difference (diff saved). The local run proves: the file parses and applies on PostgreSQL 17; INV, preconditions and postconditions pass on the replayed baseline; `rls-matrix.sql` (SQL-level `set local role` plus `set_config('request.jwt.claims', ...)` cases for outsider, member, viewer, owner, admin, anon) flips from F1-allowed to denied; the recovery keeps F1 closed. `seed-remove-local.sql` removes the two seed rows the same way as BR before any test query. It does not certify Auth, JWT or PostgREST behavior (C B.6) and its effective privileges are compared to `live/grants.json`; any provider-default difference is recorded rather than assumed. The trap deletes the data directory because the replayed migration contains the real seed literals.

**INV falsification (PR-1, PR2-16).** `APP/scripts/security/p06-inv-falsify.sh` runs each case as one aborting unit: locally, its own transaction (the mutation, the candidate's precondition block, and for post cases the candidate with the mutation injected after its DDL; then `rollback`); on BR, one `do` statement per case that executes the mutation, then the INV text, and finally raises `FALSIFY: no INV failure`, so every outcome aborts the statement and nothing persists. A case passes only if it fails with its named assertion (the exception message must begin with the expected `INV In:`, `precondition`, `postcondition` or `Qn` label); a case that fails with any other message, or does not fail, fails the script. The positive control A0 (no mutation) must pass every pre and post block on the unchanged replayed baseline, locally and on BR.

| Case | Mutation | Expected failure |
|---|---|---|
| A0 | none (positive control; pre and post blocks on the unchanged state) | no failure: INV I1 to I10, P1, P2 and Q1 to Q4 all pass |
| A1 | `wm_select` replaced by a permissive `FOR ALL` policy with the same `USING` | INV I2 (cmd) |
| A2 | `wm_update` recreated `TO authenticated` | INV I2 (roles) |
| A3 | `wm_delete` recreated `AS RESTRICTIVE` | INV I2 (permissive) |
| A4 | a fifth permissive policy `FOR INSERT WITH CHECK (true)` added | INV I1 |
| A5 | `is_workspace_admin` redefined to accept `role in ('owner','admin','member')` | INV I3 (md5) |
| A6 | `alter table public.workspaces disable trigger trg_add_owner_member` | INV I4 (enabled) |
| A7 | `alter table auth.users disable trigger on_auth_user_created` | INV I4 (enabled) |
| A8 | `alter function public.add_owner_as_member() security invoker` | INV I3 (secdef) |
| A9 | `alter table public.workspace_members force row level security` | INV I5 |
| A10 | `grant service_role to authenticated` (local only) | INV I6 |
| A11 | `wm_insert` recreated `FOR ALL` with the baseline check | P1 |
| A12 | post case: candidate DDL followed by `create policy wm_extra on public.workspace_members for all using (true)` | INV I1 in `$post$` |
| A13 | post case: candidate DDL followed by `grant update (user_id) on public.workspace_members to authenticated` | Q3 or Q4 |
| A14 | `alter table public.workspaces disable trigger trg_protect_workspace_columns` (owner protection off; the round 2 checks I1 to I6 alone would pass) | INV I4 (enabled) |
| A15 | `public.can_write_workspace(uuid)` redefined to admit `role in ('owner','admin','member','viewer')` | INV I3 (md5) |
| A16 | `revoke execute on function public.is_workspace_admin(uuid) from public, anon, authenticated` | INV I8 (helper execute) |
| A17 | extra membership trigger: `create trigger zz_falsify before insert on public.workspace_members for each row execute function sec_r1_falsify.noop_trigger()` (function created in a scratch schema in the same unit) | INV I7 (trigger set) |
| A18 | `ws_update` recreated with `with check (true)` | INV I10 |
| A19 | `revoke usage on schema public from anon` (local only) | INV I9 |
| A20 | trigger added on `public.workspace_invites` (`before delete ... execute function sec_r1_falsify.noop_trigger()`) | INV I7 (trigger set) |
| A21 | `alter function public.protect_workspace_columns() security definer` | INV I3 (secdef) |

The branch repeats A0, A1, A5, A6, A7, A14, A15, A16 and A17 in S2 on the 19-version baseline before the draft candidate is applied (real provider catalog and the real `auth.users` trigger). Each is an aborting statement, and the catalog captured after each case must equal E-S2b, the capture taken immediately before S2's candidate application (PR2-19); the last of these comparisons immediately precedes the apply.

**6f. Alternate membership-writing path inventory (C A1, C B.8, PR-9).** Read-only on PROD ($0) and repeated on BR. `APP/tests/security/sql/path-inventory.sql` returns, in one SELECT:

- every function in every non-system schema that `anon` or `authenticated` can execute (`has_function_privilege`), with schema, security mode, owner, `proconfig`, language and full definition md5; the full definitions of every SECURITY DEFINER function among them are saved, and each is dispositioned by reading its body for any write to `workspace_members` or to any table whose triggers write it (text reading is an input, not the proof; the proof for executed paths is the AC-2 to AC-13 behavior and the P0/P1 fingerprints);
- every trigger on any table in `public`, `auth` and `storage` with its function and whether that function's body writes `workspace_members` or `workspace_invites`;
- every view, materialized view and foreign table in `public` with `information_schema.views.is_insertable_into`, `is_updatable` and its dependency on `workspace_members` (`pg_depend` through `pg_rewrite`);
- rules on `workspace_members` and `workspace_invites`; publications; enabled event triggers (bodies and called routines from phase 4);
- every role that `anon` or `authenticated` can reach by membership (`pg_has_role(..., 'MEMBER')` and `set_option`) and that role's privileges on `workspace_members` (inherited-role paths);
- the PostgREST exposed schemas (phase 4) and every function in them (RPC surface); `pg_graphql` presence and the GraphQL mutation surface (T2.19);
- cron jobs and database webhooks (phase 3d inventory);
- privileges on `workspace_members` that are outside RLS (TRUNCATE, REFERENCES, TRIGGER, MAINTAIN) and whether any exposed route can exercise them (RQ-1 condition).

Plus `list_edge_functions({"project_id":"ibarpcoigmpnicljeyzu"})`, and the application source: `grep -rn -E 'workspace_members|workspace_invites|service_role|SERVICE_ROLE' "/Users/franklujan/Crafted & Company/Code/cabinetshop-io/src"` (today: reads in `src/app/app/layout.tsx:25`, `src/app/platform/shops/page.tsx:23`, the role-only update in `src/app/app/team/page.tsx:73`, invite insert and delete in `team/page.tsx:50,63`; no service-role use). Q18 (uploaded-file equality) is checked for the membership-writing files with the Vercel MCP `list_deployment_files` and `get_deployment_file_contents` on `dpl_81KsodupbGvm9fJjtiM29W11Pipn` against `git show d85c7e6:<path>`; an unexplained membership-writing difference blocks candidate approval (C B.9 Q18).

**Indirect-write exclusion for the migration itself (AC-11).** The migration mutates only `public.workspace_members` policies and ACLs. Indirect writes anywhere in `public` or `auth` are excluded by these facts, each with its evidence: (1) row-level triggers do not fire on DDL, and the migration issues no DML; (2) DDL can fire event triggers: every enabled event trigger whose `evttags` include or do not restrict `DROP POLICY`, `CREATE POLICY`, `GRANT` or `REVOKE` is listed with its full body and called routines (phase 4), and each is dispositioned as "no table write" (for example a `NOTIFY` for the PostgREST schema cache) or blocks freeze until Codex reviews it; (3) the assertions call only the read-only functions listed in 6b; (4) the provider writes its own ledger row in `supabase_migrations`, outside `public` and `auth`, which is the expected bookkeeping; (5) the authoritative check is the complete fingerprint P0 versus P1 of every `public` table and `auth.users` (T10.1); `pg_stat_user_tables` and `pg_stat_all_tables` counter deltas are supplemental only (they are cumulative statistics flushed per backend; `pg_stat_force_next_flush()` affects only the calling backend and cannot force the migration backend's counters to appear), so zero sampled deltas are never accepted as proof on their own.

The result is `EV/phase06/path-inventory.md` with one disposition per path: covered by `wm_insert` or grants (PostgREST, GraphQL if enabled), privileged trusted path (`add_owner_as_member`, `handle_new_user`), not a write path, or blocking.

**Files.** New: `APP/supabase/candidates/security_r1_membership_insert_policy.sql`, `APP/supabase/candidates/probe_atomicity_forward.sql`, `probe_atomicity_recovery.sql`, `probe_atomicity_inverse.sql`, `APP/scripts/security/stored-form.mjs`, `emit-query.mjs`, `static-dispositions.mjs`, `p06-static-scan.sh`, `p06-local-rehearsal.sh`, `p06-inv-falsify.sh`, `check-local-matrix.mjs`, `APP/tests/security/static-allowed.json`, `APP/tests/security/inv-identical.test.ts`, `APP/tests/security/local/stub-supabase.sql`, `seed-remove-local.sql`, `rls-matrix.sql`, `canon-cases.sql`, `APP/tests/security/sql/path-inventory.sql`, `state-classify.sql`. EV: `phase06/static-scan.txt`, `local-*.txt`, `local-inv-falsify.txt`, `auth-uid-def.sql`, `path-inventory.md`, `candidate-identity.md` (RAW, TRANSFORM_V, TRANSFORM_SHA, STORED, assignment rule, name, CANDIDATE_SHA, freeze time).
**ACs served.** AC-1 (F1 removal), AC-2, AC-4, AC-11, R1 to R5, R9.
**Exit evidence.** Local rehearsal exit 0 with the matrix flipped and recovery keeping F1 closed; A1 to A13 each failing as expected; static scan dispositions complete; inventory with no unexplained write path and the RQ-1 condition met; identity record complete (version rule as observed in S2).
**Owner, model.** Claude, Opus high (`model: "opus"`, effort high).
**Gate.** B: the candidate SQL and identity are reviewed in Codex's adversarial security pass (phase 9) before any production use; drafting and local rehearsal are A.
**Blocked by.** Nothing for drafting, 6b, 6e and the PROD half of 6f ($0). Freeze waits for S2.

### Phase 7. Preservation, detection, helper evaluation and recovery artifacts (D §4.7, C AC-7, AC-10, AC-12, AC-14, C B.7 items 5 and 6; PR-2, PR-10, PR-11, PR-12)

**Goal.** Supply the exact read-only queries for preservation and detection, the production read-only call form, the helper-evaluation transaction, the preflight manifest, the separate historical-exception report, detector falsification, backup evidence, the literal inverse and preferred recovery SQL, and the failure-to-action table.

**7.0 Connector context probe and the production call form F-RO (PR-11, PR2-23).** C AC-7 requires confirming the connector preserves transaction and connection context. **Leakage and cleanup experiments run only on BR**, in stage S2, never on PROD. The tool is `mcp__e4279b55-80b7-42af-81c5-997712a62bf3__execute_sql` throughout. Every probe string begins with the comment `/* SEC_R1_NONCE_<n> */`, so its backend can be found in `pg_stat_activity.query` even after an error (transaction-local settings such as `application_name` are reset during abort processing and cannot identify it).

Branch probes (each call's full response saved verbatim to `EV/phase07/connector-probe/`):

1. **Result-set shape.** The F-RO-T template below with one select returning the envelope (`nonce`, `cu`, `iso`, `ro`, `tz`, `ds`) and `pg_backend_pid()`. Records whether the connector returns the select's rows, only the last statement's (empty) result, or all result sets.
2. **Error mid-call, three repetitions.** The F-RO-T template with `select 1/0;` before the final select. Then a separate privileged single-statement call: `select pid, state, xact_start, backend_start from pg_stat_activity where query like '%SEC_R1_NONCE_<n>%' and pid <> pg_backend_pid()`, read within 5 seconds of the error response and again after 60 seconds. Pass for a repetition: no row whose `state` is `idle in transaction` or `idle in transaction (aborted)`. Three repetitions with fresh nonces.
3. **Cancelled call, three repetitions each way.** (a) Server-side cancellation by timeout: the template with `SET LOCAL statement_timeout = '1s'` and `select pg_sleep(5)` before the final select (expect SQLSTATE `57014`). (b) Explicit cancellation: the template with `select pg_sleep(20)`, while a parallel privileged call runs `select pg_cancel_backend(pid) from pg_stat_activity where query like '%SEC_R1_NONCE_<n>%' and pid <> pg_backend_pid()`. After each, the probe 2 check must show no idle-in-transaction or aborted session for that nonce.
4. **Leakage, bounded.** A template variant without `ROLLBACK`, followed by 20 single-statement calls `select current_user, current_setting('transaction_read_only'), current_setting('request.jwt.claims', true), pg_backend_pid(), now()` and one `pg_stat_activity` read. Cleanup bound: after at most 20 calls or 60 seconds, `select pg_terminate_backend(pid) from pg_stat_activity where query like '%SEC_R1_NONCE_<n>%' and pid <> pg_backend_pid()` on BR only; then the activity query must return zero rows. This probe characterizes what happens without `ROLLBACK`; it never qualifies a form.
5. **F-RO-D envelope, isolation and cleanup.** The F-RO-D template with the envelope only. Records whether the first-statement `SET TRANSACTION` is accepted inside the DO body and whether the envelope reports `iso = repeatable read`, `ro = on`, `tz = UTC` and `ds = ISO, YMD`; then the probe 2 and probe 3 cleanup checks for this form (an induced `1/0` inside the body, a timeout and an explicit cancel), three repetitions each.

**Templates (complete).** `render-sql.mjs` renders every multi-statement read-only query file into one of these two wrappers. `{{SETTINGS}}` is the fixed block `SET LOCAL timezone TO 'UTC'; SET LOCAL datestyle TO 'ISO, YMD'; SET LOCAL intervalstyle TO 'postgres'; SET LOCAL extra_float_digits TO 1; SET LOCAL bytea_output TO 'hex';`. `{{ROLE}}` is `SET LOCAL ROLE authenticated;` (or `anon`) for helper evaluation and empty for the privileged catalog, fingerprint, binding and detector reads, which run as the connector role inside the read-only transaction. `{{CLAIMS}}` is empty except for helper evaluation (7.7). `{{BODY}}` is the file's select list; every result carries the envelope `'<NONCE>' AS nonce, current_user AS cu, current_setting('transaction_isolation') AS iso, current_setting('transaction_read_only') AS ro, current_setting('TimeZone') AS tz, current_setting('DateStyle') AS ds`.

F-RO-T:

```sql
/* SEC_R1_NONCE_<NONCE> */
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '30s';
{{SETTINGS}}
{{ROLE}}
{{CLAIMS}}
{{BODY}}
ROLLBACK;
```

F-RO-T relies on the connector ending each call's transaction and connection state when the call ends, whether in success, error or cancellation. That reliance is admitted only by probes 2 and 3; no `idle_in_transaction_session_timeout` guarantee is claimed, because transaction-local settings are reset during abort processing while a connection could remain in the failed transaction state awaiting `ROLLBACK`.

F-RO-D:

```sql
/* SEC_R1_NONCE_<NONCE> */
do $ro$
declare v jsonb;
begin
  SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
  SET LOCAL statement_timeout = '30s';
  {{SETTINGS}}
  {{ROLE}}
  {{CLAIMS}}            -- as PERFORM set_config(...) statements
  {{BODY}}              -- as: select jsonb_build_object(...) into v;
  v := v || jsonb_build_object('nonce', '<NONCE>', 'cu', current_user,
         'iso', current_setting('transaction_isolation'), 'ro', current_setting('transaction_read_only'),
         'tz', current_setting('TimeZone'), 'ds', current_setting('DateStyle'));
  raise exception using errcode = 'P0001', message = 'SEC_R1_RESULT:' || v::text;
end
$ro$;
```

A DO block runs inside its statement's implicit transaction, so `SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY` applies when it is the first action of the body, and the final raise aborts that implicit transaction, so nothing persists and nothing stays open. PostgreSQL rejects `SET TRANSACTION ISOLATION LEVEL` once the transaction has taken a snapshot; whether executing the DO statement has already taken one is not assumed. Probe 5 decides it: if the statement is rejected (SQLSTATE `25001`) or the envelope reports any isolation other than `repeatable read`, F-RO-D is not selectable. The caller validates `iso` and `ro` from the envelope on every F-RO-D result.

**F-RO selection (PR2-23).** Branch-proven error cleanup is a selection prerequisite. A form is selectable only if: its success probe returns the envelope; all three error repetitions and all six cancellation repetitions for that form show, by privileged `pg_stat_activity` reads, no connector session left idle in transaction or in the aborted state; and its envelope reports `iso = repeatable read`, `ro = on`, `tz = UTC` and `ds = ISO, YMD`. **No successful SELECT alone qualifies a form.** F-RO-T is preferred when both qualify; F-RO-D is used when only it qualifies. If neither qualifies, every PROD multi-statement capture (fingerprints, helper evaluation, CANON binding, detector, exception report) is blocked, and with it activation; the evidence goes to Codex.

**Result envelope and pass rule.** Every F-RO query returns a nonce chosen per call (`SEC_R1_NONCE_<uuid>`). A result counts only if the response contains the expected nonce, valid JSON, `ro = on`, `iso = repeatable read`, `tz = UTC`, `ds = ISO, YMD` and the expected current user (`authenticated` or `anon` for helper evaluation; the connector role otherwise). For F-RO-D the only accepted error is SQLSTATE `P0001` with a message beginning `SEC_R1_RESULT:` and the expected nonce; any other error, a missing or truncated result, a timeout, or a wrong nonce is a **failed check, never a pass**. A failed check may be retried once with a new nonce after a single-statement context read (`select current_user, current_setting('transaction_read_only'), now()`); a second failure blocks the check (and, at preflight, blocks activation). The PROD use of F-RO happens only after the branch probes (timeline order 14 onward).

**7.1 Full-row fingerprint (AC-10), one consistent snapshot.** `APP/tests/security/sql/fingerprint-all.sql`, rendered into the selected F-RO wrapper (7.0); shown in F-RO-T form with `{{SETTINGS}}` expanded, no role change and no claims (`<NONCE>` is replaced per call by `emit-query.mjs`):

```sql
/* SEC_R1_NONCE_<NONCE> */
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '30s';
SET LOCAL timezone TO 'UTC';
SET LOCAL datestyle TO 'ISO, YMD';
SET LOCAL intervalstyle TO 'postgres';
SET LOCAL extra_float_digits TO 1;
SET LOCAL bytea_output TO 'hex';
select '<NONCE>' as nonce, current_user as cu, current_setting('transaction_isolation') as iso, current_setting('transaction_read_only') as ro,
       current_setting('TimeZone') as tz, current_setting('DateStyle') as ds, now() as captured_at, txid_current_snapshot()::text as snapshot,
       json_agg(json_build_object('table', t.fq, 'n', json_array_length(x.r), 'agg_sha256', encode(sha256(convert_to(x.r::text, 'UTF8')), 'hex'), 'row_md5', x.r) order by t.fq) as tables
from (
  select format('%I.%I', n.nspname, c.relname) as fq
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind in ('r', 'p')
  union all select 'auth.users'
) t
cross join lateral (
  select ((xpath('/row/j/text()', query_to_xml(format(
     'select coalesce(json_agg(h order by h), ''[]''::json)::text as j from (select md5(row_to_json(x)::text) as h from %s x) s', t.fq),
     false, true, '')))[1])::text::json as r
) x;
ROLLBACK;
```

`row_to_json` covers every stored column of each row. The settings pin every value-formatting input. REPEATABLE READ makes all `query_to_xml` sub-queries share one snapshot. Output is md5 values only, so no record content or Auth secret leaves the database. The target list is compared with the phase 4 inventory (expected 26 public tables plus `auth.users`).

**7.2 Keyed comparisons (AC-10 named tables) and `auth.users` (PR-12).** `APP/tests/security/sql/fingerprint-keyed.sql`, rendered into the same F-RO wrapper as 7.1 (settings, envelope and `ROLLBACK` included):

```sql
select json_build_object(
  'workspace_members', (select json_agg(json_build_object('k', workspace_id::text || '/' || user_id::text, 'h', md5(row_to_json(m)::text)) order by workspace_id, user_id) from public.workspace_members m),
  'workspaces',        (select json_agg(json_build_object('k', id, 'h', md5(row_to_json(w)::text)) order by id) from public.workspaces w),
  'workspace_invites', (select json_agg(json_build_object('k', id, 'h', md5(row_to_json(i)::text)) order by id) from public.workspace_invites i),
  'shop_database',     (select json_agg(json_build_object('k', id, 'h', md5(row_to_json(p)::text)) order by id) from public.shop_database p),
  'platform_admins',   (select json_agg(json_build_object('k', md5(lower(email)), 'h', md5(row_to_json(a)::text)) order by md5(lower(email))) from public.platform_admins a),
  'auth_users',        (select json_agg(json_build_object('k', id, 'full', md5(row_to_json(u)::text),
                          'cols', (select jsonb_object_agg(e.key, md5(coalesce(e.value::text, 'null'))) from jsonb_each(to_jsonb(u)) e),
                          'stable', md5((to_jsonb(u) - array['last_sign_in_at','updated_at','confirmation_sent_at','recovery_sent_at','email_change_sent_at','reauthentication_sent_at'])::text)) order by id) from auth.users u)
) as keyed;
```

**The complete fingerprint (`full`, and the `fingerprint-all` table hashes) is authoritative.** `stable` is a diagnostic only. For every row whose `full` differs between two captures, `compare-fingerprints.mjs` lists the exact changed columns from `cols` (per-column md5 values; no values leave the database). Each difference passes only if all of these hold: (a) every changed column is one of the volatile Auth columns; (b) independently correlated activity explains it: an Auth log entry for that user id and a sign-in or token event inside the capture interval (`query_logs` on `auth_logs`, user id and event type only), and the `last_sign_in_at` value read separately (`select id, last_sign_in_at, updated_at from auth.users where id = '<id>'`) falls inside the interval; (c) the candidate cannot have caused it (the apply happened outside the activity's timestamp, and the migration issues no DML). An unexplained difference fails preservation. No candidate-caused Auth write is exempt.

**7.3 Canonical membership serialization CANON (PR-2, PR2-17).** One fragment, `APP/tests/security/sql/canon/membership-canon.sql`, is the only definition:

```sql
-- CANON(m): typed canonical serialization of one public.workspace_members row.
-- A fixed JSON array of every stored column in the table's attnum order
-- (workspace_id, user_id, role, invited_email, joined_at); SQL NULL as JSON null;
-- strings JSON-escaped; the timestamp as its lossless text cast, rendered only
-- inside a query that has set TimeZone 'UTC' and DateStyle 'ISO, YMD'.
jsonb_build_array(
  m.workspace_id::text,
  m.user_id::text,
  m.role,
  m.invited_email,
  case when m.joined_at is null then 'null'::jsonb else to_jsonb(m.joined_at::text) end
)::text
```

**Why the timestamp encoding is lossless.** Within the canonical query, `SET LOCAL timezone TO 'UTC'` and `SET LOCAL datestyle TO 'ISO, YMD'` are in force (both are part of `{{SETTINGS}}` in every F-RO wrapper, and the envelope reports `tz` and `ds`, so a query rendered without them fails the pass rule). Under those settings the text cast of a `timestamptz` carries the whole value: the microseconds (trailing zeros are dropped, which is unambiguous), the `+00` offset, the ` BC` suffix for the era, and the words `infinity` and `-infinity` for the non-finite values. NULL is the JSON `null`, while every non-null value, finite or not, is a JSON string. NULL, `infinity`, `-infinity`, and an AD instant and the BC instant with the same year, date and time fields therefore all encode differently. The round 2 encoding `to_char(m.joined_at at time zone 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"')` is withdrawn: it dropped the era and returned SQL NULL for both infinities. The fragment's column order is now the table's actual order (round 2 placed `joined_at` before `invited_email`).

Its hash form is `encode(sha256(convert_to({{CANON(m)}}, 'UTF8')), 'hex')`. `APP/scripts/security/render-sql.mjs` replaces every `{{CANON(m)}}` and `{{CANON_SHA(m)}}` token in the templates (`exceptions-bind.sql.tmpl`, `detector.sql.tmpl`, `exception-report.sql.tmpl`, `canon-cases.sql.tmpl`) with the fragment text, renders each into the selected F-RO wrapper (so `{{SETTINGS}}` always precedes it), writes the rendered files, and records each rendered file's SHA-256 together with the fragment's SHA-256. `APP/tests/security/canon-render.test.ts` (hermetic) asserts that every rendered file contains the fragment byte for byte, contains `SET LOCAL timezone TO 'UTC'` and `SET LOCAL datestyle TO 'ISO, YMD'` before the fragment, and that no template computes a membership hash any other way. The schema guard `CANON_SCHEMA` checks the exact column list and types in order, `select json_agg(json_build_array(column_name, data_type, is_nullable) order by ordinal_position) from information_schema.columns where table_schema = 'public' and table_name = 'workspace_members'`, which must equal

`[["workspace_id","uuid","NO"],["user_id","uuid","NO"],["role","text","NO"],["invited_email","text","YES"],["joined_at","timestamp with time zone","YES"]]`

(order and nullability from `supabase/migrations/20260408155240_init_cabinetshop_schema.sql` lines 16 to 23 and follow-up §3; re-captured from PROD in phase 4, where any difference from this literal stops phase 7 and goes to Codex). The fragment's declared order is the same list. A different list means CANON no longer covers every column exactly and blocks.

**CANON tests** (`canon-cases.sql.tmpl`, run on local PostgreSQL 17 in 6e and on BR in S6 with privileged SQL in a transaction that is rolled back, on a scratch copy `create temp table canon_scratch (like public.workspace_members including defaults)`; not F-RO, because it writes the scratch table), each asserting that the hash differs between the two values named and is identical on re-computation: `invited_email` NULL versus the literal two-character text `\N`; NULL versus empty string; a value containing `|`, `,`, `"`, `[`, `]` and a backslash versus the same value with the delimiter moved; `joined_at` NULL versus `infinity`; NULL versus `-infinity`; `infinity` versus `-infinity`; `0001-06-01 12:00:00+00` versus `0001-06-01 12:00:00+00 BC` (an AD/BC pair with identical year, date and time fields); a finite value changed by one microsecond; a change in each of the five columns separately. In addition, the same rows rendered under `SET LOCAL timezone TO 'America/Chicago'` and `SET LOCAL datestyle TO 'SQL, DMY'` must be refused by the pass rule (`tz` and `ds` do not match), proving that a rendering without the canonical settings cannot pass.

Binding read on PROD ($0, read-only, in the selected F-RO form, so after the branch probes; timeline order 14), rendered from `exceptions-bind.sql.tmpl`, saved to `EV/phase07/exceptions-bound.json` (the body inside the wrapper):

```sql
select '<NONCE>' as nonce, current_user as cu, current_setting('transaction_isolation') as iso, current_setting('transaction_read_only') as ro,
       current_setting('TimeZone') as tz, current_setting('DateStyle') as ds, now() as queried_at, {{CANON_SCHEMA}} as schema,
       json_agg(json_build_object('ws', m.workspace_id, 'user', m.user_id, 'role', m.role,
         'invited_email_is_null', m.invited_email is null,
         'joined_at_text', case when m.joined_at is null then null else m.joined_at::text end,
         'canon_sha256', {{CANON_SHA(m)}}) order by m.workspace_id, m.user_id) as rows
  from public.workspace_members m;
```

The `query` string is produced by `emit-query.mjs` from the rendered file, so no escaping is done by hand. Expected: the schema guard equal to the literal above; the two exception rows equal C AC-12's table field by field (`15b23bd7-bc01-45b5-9208-094baee6aaee` / `6c03e7c4-c94d-4b5a-a57e-2cc450242b03` / `member` / joined_at `2026-04-08T18:17:54.383237Z`, and `e44a5e21-d9d2-417f-bc18-86b96db188f7` / `c31c4f38-889e-4355-9910-dd96ed948d3d` / `viewer` / `2026-06-10T22:03:15.436859Z`, both `invited_email` null), where `compare-exceptions.mjs` parses the contract's `...Z` rendering and `joined_at_text` to the same UTC microsecond instant (and the same era) before comparing.

**Bindings recomputed after the serializer change (PR2-17).** No CANON hash has been computed against PROD under the round 2 serializer (nothing in this plan has been executed), so there is no stored binding to migrate; every `<EXC*_SHA>` and `<M*_SHA>` value is computed only with the corrected fragment. The exception **tuples are unchanged** by the correction: the same two (workspace, user, role, invited_email, joined_at) tuples of C AC-12 are bound; only their serialization changed. Predicted CANON texts and hashes, computed locally on 2026-11-08 from the C AC-12 tuples under the corrected rule, to be confirmed and never assumed (the database value must equal the prediction; any difference stops phase 7 and goes to Codex with both values):

| Exception | Predicted CANON text | Predicted SHA-256 |
|---|---|---|
| EXC1 | `["15b23bd7-bc01-45b5-9208-094baee6aaee", "6c03e7c4-c94d-4b5a-a57e-2cc450242b03", "member", null, "2026-04-08 18:17:54.383237+00"]` | `1e191930cfc1129cc4d2addb83c01a3ac162823cf9ff1b90f25eed986b37bffa` |
| EXC2 | `["e44a5e21-d9d2-417f-bc18-86b96db188f7", "c31c4f38-889e-4355-9910-dd96ed948d3d", "viewer", null, "2026-06-10 22:03:15.436859+00"]` | `aa562f3e3219fc86cc372479a9f81ad76d3c6e7977d838af03696b938c5df2d4` |

Any discrepancy in a tuple stops phase 7 and goes to Codex (C AC-12: "cannot be silently incorporated"); exceptions are never rebound to make a test pass. The two database `canon_sha256` values become `<EXC1_SHA>` and `<EXC2_SHA>`; all five rows become the preflight manifest `<M1..M5>`.

**7.4 Blocking detector (AC-12).** Template `APP/tests/security/sql/detector.sql.tmpl`, rendered (like `exception-report.sql.tmpl` in 7.5) into the selected F-RO wrapper, so the canonical settings are in force and the envelope is checked; instances `detector-prod.sql` and `detector-branch.sql` substitute only the manifest, evidence and exception VALUES blocks; each rendered file's SHA-256 and the substitution are recorded; `<CANON_SCHEMA_EXPECTED>` is the literal of 7.3. Every comparison is null-safe.

```sql
with
canon as (
  select m.workspace_id, m.user_id, m.role, m.joined_at, m.invited_email, {{CANON_SHA(m)}} as h
    from public.workspace_members m
),
manifest(workspace_id, user_id, h) as (values
  ('<M1_WS>'::uuid, '<M1_USER>'::uuid, '<M1_SHA>'),
  ('<M2_WS>'::uuid, '<M2_USER>'::uuid, '<M2_SHA>'),
  ('<M3_WS>'::uuid, '<M3_USER>'::uuid, '<M3_SHA>'),
  ('<M4_WS>'::uuid, '<M4_USER>'::uuid, '<M4_SHA>'),
  ('<M5_WS>'::uuid, '<M5_USER>'::uuid, '<M5_SHA>')
),
-- Independently evidenced non-owner authorizations. Empty for production release 1:
-- no receipt exists (followup section 10). Kept separate from the exceptions by design.
authorized_evidence(workspace_id, user_id, role, evidence_ref) as (
  select null::uuid, null::uuid, null::text, null::text where false
),
historical_exception(workspace_id, user_id, role, h) as (values
  ('15b23bd7-bc01-45b5-9208-094baee6aaee'::uuid, '6c03e7c4-c94d-4b5a-a57e-2cc450242b03'::uuid, 'member', '<EXC1_SHA>'),
  ('e44a5e21-d9d2-417f-bc18-86b96db188f7'::uuid, 'c31c4f38-889e-4355-9910-dd96ed948d3d'::uuid, 'viewer', '<EXC2_SHA>')
),
findings as (
  select 'missing_workspace' as finding, c.workspace_id, c.user_id, c.role from canon c
   where not exists (select 1 from public.workspaces w where w.id = c.workspace_id)
  union all
  select 'missing_user', c.workspace_id, c.user_id, c.role from canon c
   where not exists (select 1 from auth.users u where u.id = c.user_id)
  union all
  select 'owner_not_workspace_owner', c.workspace_id, c.user_id, c.role from canon c
    join public.workspaces w on w.id = c.workspace_id
   where c.role = 'owner' and c.user_id is distinct from w.owner_id
  union all
  select 'owner_not_bootstrap_shape', c.workspace_id, c.user_id, c.role from canon c
    join public.workspaces w on w.id = c.workspace_id
   where c.role = 'owner' and (c.joined_at is distinct from w.created_at or c.invited_email is not null)
  union all
  select 'missing_owner_membership', w.id, w.owner_id, null from public.workspaces w
   where not exists (select 1 from public.workspace_members m where m.workspace_id = w.id and m.role = 'owner' and m.user_id = w.owner_id)
  union all
  select 'multiple_owners', c.workspace_id, null, 'owner' from canon c
   where c.role = 'owner' group by c.workspace_id having count(*) > 1
  union all
  select 'role_null_or_unknown', c.workspace_id, c.user_id, c.role from canon c
   where c.role is null or c.role not in ('owner', 'admin', 'member', 'viewer')
  union all
  select 'non_owner_without_evidence', c.workspace_id, c.user_id, c.role from canon c
   where c.role is distinct from 'owner'
     and not exists (select 1 from authorized_evidence e where e.workspace_id = c.workspace_id and e.user_id = c.user_id and e.role is not distinct from c.role)
     and not exists (select 1 from historical_exception x where x.workspace_id = c.workspace_id and x.user_id = c.user_id and x.role is not distinct from c.role and x.h = c.h)
  union all
  select 'exception_changed_or_missing', x.workspace_id, x.user_id, x.role from historical_exception x
   where not exists (select 1 from canon c where c.workspace_id = x.workspace_id and c.user_id = x.user_id and c.h = x.h)
  union all
  select 'manifest_added', c.workspace_id, c.user_id, c.role from canon c
   where not exists (select 1 from manifest f where f.workspace_id = c.workspace_id and f.user_id = c.user_id)
  union all
  select 'manifest_removed', f.workspace_id, f.user_id, null from manifest f
   where not exists (select 1 from canon c where c.workspace_id = f.workspace_id and c.user_id = f.user_id)
  union all
  select 'manifest_value_changed', c.workspace_id, c.user_id, c.role from canon c
    join manifest f on f.workspace_id = c.workspace_id and f.user_id = c.user_id
   where f.h is distinct from c.h
  union all
  select 'membership_schema_changed', null, null, null
   where {{CANON_SCHEMA}}::jsonb is distinct from '<CANON_SCHEMA_EXPECTED>'::jsonb
)
select now() as checked_at, count(*) as blocking_findings, coalesce(json_agg(findings), '[]'::json) as detail from findings;
```

**RQ-4 ruling applied.** `owner_not_bootstrap_shape` is a consistency check for the reviewed baseline only: in that baseline the bootstrap trigger wrote each owner row in the same transaction as its workspace, so `joined_at` equals `workspaces.created_at` (observed for all three production owners in `followup` §6) and `invited_email` is null. It is not independent authorization evidence, and it is not a universal consequence (a client could supply workspace timestamps on INSERT). It is null-safe (`is distinct from`), the reviewed owner tuples are preserved in the manifest, and the historical provenance exceptions stay a separate list.

**7.5 Separate historical-exception report (AC-12).** `APP/tests/security/sql/exception-report.sql.tmpl`:

```sql
with historical_exception(workspace_id, user_id, role, h) as (values
  ('15b23bd7-bc01-45b5-9208-094baee6aaee'::uuid, '6c03e7c4-c94d-4b5a-a57e-2cc450242b03'::uuid, 'member', '<EXC1_SHA>'),
  ('e44a5e21-d9d2-417f-bc18-86b96db188f7'::uuid, 'c31c4f38-889e-4355-9910-dd96ed948d3d'::uuid, 'viewer', '<EXC2_SHA>'))
select now() as checked_at, x.workspace_id, x.user_id, x.role,
       case when m.user_id is null then 'missing'
            when {{CANON_SHA(m)}} = x.h then 'present_unchanged'
            else 'changed' end as status,
       'historical provenance unresolved; preserved under the release-1 contract exception' as label
  from historical_exception x
  left join public.workspace_members m on m.workspace_id = x.workspace_id and m.user_id = x.user_id
 order by x.workspace_id;
```

Release wording is fixed by C AC-12: "zero blocking membership findings; two unchanged historical provenance exceptions".

**7.6 Detector falsification (branch, synthetic only, stage S6 under LOCK `maintenance`).** Instance `detector-branch.sql`: the same template with the branch manifest and two synthetic stand-in exceptions (`mem-a`'s and `view-a`'s memberships, canonical hashes bound as in 7.3). Each case runs its mutation with privileged SQL on BR, runs the detector and report, then restores and re-runs the clean detector (zero findings) before the next case:

| Case | Mutation on BR (privileged SQL, synthetic rows) | Expected detector result | Expected exception report |
|---|---|---|---|
| F0 clean | none | 0 findings | both `present_unchanged` |
| F1 changed exception role | `update public.workspace_members set role='viewer' where workspace_id='<W-A>' and user_id='<mem-a>'` | `exception_changed_or_missing`, `non_owner_without_evidence`, `manifest_value_changed` | one `changed` |
| F1n exception email NULL to literal | `update ... set invited_email = E'\\N' where workspace_id='<W-A>' and user_id='<mem-a>'` | `exception_changed_or_missing`, `non_owner_without_evidence`, `manifest_value_changed` | one `changed` |
| F1e exception email NULL to empty | `update ... set invited_email = '' where ...<mem-a>` | same as F1n | one `changed` |
| F1t exception timestamp, one microsecond | `update ... set joined_at = joined_at + interval '1 microsecond' where ...<view-a>` | `exception_changed_or_missing`, `non_owner_without_evidence`, `manifest_value_changed` | one `changed` |
| F1bc exception timestamp, AD to BC | `update ... set joined_at = ((to_char(joined_at at time zone 'UTC', 'YYYY-MM-DD HH24:MI:SS.US') || ' BC')::timestamp at time zone 'UTC') where ...<view-a>` (same year, date and time fields, other era) | same as F1t | one `changed` |
| F1inf exception timestamp to infinity | `update ... set joined_at = 'infinity' where ...<view-a>` | same as F1t | one `changed` |
| F1ninf exception timestamp to negative infinity | `update ... set joined_at = '-infinity' where ...<view-a>` | same as F1t | one `changed` |
| F1null exception timestamp to NULL | `update ... set joined_at = null where ...<view-a>` (the column is nullable per CANON_SCHEMA) | same as F1t | one `changed` |
| F2 unrelated unexplained membership | `insert into public.workspace_members(workspace_id,user_id,role) values ('<W-A>','<out>','member')` | `non_owner_without_evidence`, `manifest_added` | both `present_unchanged` |
| F3 missing owner | `delete from public.workspace_members where workspace_id='<W-B>' and role='owner'` | `missing_owner_membership`, `manifest_removed` | unchanged |
| F4 unexpected removal | `delete from public.workspace_members where workspace_id='<W-A>' and user_id='<adm-a>'` | `manifest_removed` | unchanged |
| F5 exception removed | `delete ... where workspace_id='<W-A>' and user_id='<view-a>'` | `exception_changed_or_missing`, `manifest_removed` | one `missing` |
| F6 second owner | `insert ... values ('<W-A>','<own-b>','owner')` | `multiple_owners`, `owner_not_workspace_owner`, `owner_not_bootstrap_shape`, `manifest_added` | unchanged |
| F7 owner timestamp NULL-safe | on a scratch copy if `joined_at` is NOT NULL, else on W-B's owner row: `update ... set joined_at = null where workspace_id='<W-B>' and role='owner'` | `owner_not_bootstrap_shape`, `manifest_value_changed` | unchanged |
| F8 owner invited_email set | `update ... set invited_email = 'x@example.com' where workspace_id='<W-B>' and role='owner'` | `owner_not_bootstrap_shape`, `manifest_value_changed` | unchanged |

Each mutation's SQL and its restore SQL are saved in `APP/tests/security/sql/falsification/F*.sql`; the restore restores the exact prior values from a pre-case capture of the row (CANON plus raw columns, branch only), and the post-restore detector must return 0 findings with the bound hashes unchanged.

**7.7 Helper evaluation (AC-7), read-only, per principal.** `APP/tests/security/sql/helper-eval.sql.tmpl`, rendered into the selected F-RO wrapper (7.0) with `{{ROLE}}` = `SET LOCAL ROLE authenticated;` (or `anon`) and the claims statements below as `{{CLAIMS}}`; shown in F-RO-T form:

```sql
/* SEC_R1_NONCE_<NONCE> */
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL statement_timeout = '30s';
{{SETTINGS}}
SET LOCAL ROLE authenticated;
select set_config('request.jwt.claim.sub', '', true)  as legacy_sub_cleared,
       set_config('request.jwt.claim.role', '', true) as legacy_role_cleared,
       set_config('request.jwt.claims', json_build_object('sub', '<USER_ID>', 'role', 'authenticated')::text, true) as claims_set;
select json_build_object(
  'nonce', '<NONCE>',
  'principal', '<USER_ID>',
  'current_user', current_user,
  'auth_uid', auth.uid(),
  'uid_matches', auth.uid() = '<USER_ID>'::uuid,
  'is_superuser', (select rolsuper from pg_roles where rolname = current_user),
  'bypassrls', (select rolbypassrls from pg_roles where rolname = current_user),
  'owns_workspace_members', (select pg_get_userbyid(relowner) = current_user from pg_class where oid = 'public.workspace_members'::regclass),
  'read_only', current_setting('transaction_read_only'),
  'iso', current_setting('transaction_isolation'),
  'tz', current_setting('TimeZone'),
  'ds', current_setting('DateStyle'),
  'current_workspaces', (select coalesce(json_agg(w order by w), '[]'::json) from public.current_workspaces() w),
  'per_workspace', (select json_agg(json_build_object('ws', ws, 'can_write', public.can_write_workspace(ws), 'is_admin', public.is_workspace_admin(ws)) order by ws)
                      from unnest(array[<WORKSPACE_LIST>, '00000000-0000-0000-0000-000000000000'::uuid]) ws)
) as result;
ROLLBACK;
```

The legacy settings cleared are those the actual `auth.uid()` definition reads (saved in phase 6e as `EV/phase06/auth-uid-def.sql`); if that definition reads other keys, they are cleared too and the template is updated. A principal's result is accepted only if `uid_matches` is true, `current_user` is `authenticated`, and `is_superuser`, `bypassrls` and `owns_workspace_members` are all false. The anonymous variant uses `set local role anon` and claims `{"role":"anon"}`, expecting `auth_uid` null. On PROD, principals are the five existing members (`0ddd7dc9-...`, `6c03e7c4-...`, `fa429f73-...`, `f35aa4f8-...`, `c31c4f38-...`, full ids in `live/row-counts.json`) plus anon; `<WORKSPACE_LIST>` is the three production workspace ids. Each principal is a separate call; claims are replaced completely per call. Expected results follow the C AC-7 table; pre and post sets are compared by `APP/scripts/security/compare-helpers.mjs`. On BR the same template runs for every fixture against W-A, W-B, W-E and the unrelated UUID.

**7.8 Literal inverse SQL.** `APP/supabase/candidates/security_r1_inverse_literal.sql`. Restores the previous DDL text and effective ACL state and therefore reopens F1; production use requires the recorded Lane B decision in C B.7.

```sql
-- security_r1_inverse_literal
-- WARNING: restores the pre-release-1 membership policy and grants. This REOPENS F1
-- (self-enrollment into any workspace with any role, including owner).
-- Production execution requires a recorded Lane B decision (contract B.7).

do $pre$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- INV BEGIN
  -- (byte-identical INV block, I1 to I10)
  -- INV END
  -- Candidate wm_insert shape (identical to the forward file's Q1).
  select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
    into v_cmd, v_perm, v_roles, v_qual, v_wc
    from pg_policy p where p.polrelid = 'public.workspace_members'::regclass and p.polname = 'wm_insert';
  if not found or v_cmd is distinct from 'a' or v_perm is distinct from true or v_roles is distinct from array[0::oid] or v_qual is not null
     or v_wc is distinct from '(is_workspace_admin(workspace_id) AND (role = ANY (ARRAY[''admin''::text, ''member''::text, ''viewer''::text])))' then
    raise exception 'precondition failed: wm_insert is not the release-1 candidate shape';
  end if;
end
$pre$;

drop policy wm_insert on public.workspace_members;
create policy wm_insert on public.workspace_members
  for insert
  with check ((user_id = auth.uid()) or is_workspace_admin(workspace_id));

revoke update (role) on public.workspace_members from authenticated;
grant update on public.workspace_members to authenticated;
grant insert, update, delete on public.workspace_members to anon;

do $post$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- INV BEGIN
  -- (byte-identical INV block, I1 to I10)
  -- INV END
  select p.polcmd::text, p.polpermissive, p.polroles, pg_get_expr(p.polqual, p.polrelid), pg_get_expr(p.polwithcheck, p.polrelid)
    into v_cmd, v_perm, v_roles, v_qual, v_wc
    from pg_policy p where p.polrelid = 'public.workspace_members'::regclass and p.polname = 'wm_insert';
  if not found or v_cmd is distinct from 'a' or v_perm is distinct from true or v_roles is distinct from array[0::oid] or v_qual is not null
     or v_wc is distinct from '((user_id = auth.uid()) OR is_workspace_admin(workspace_id))' then
    raise exception 'postcondition: wm_insert not restored to the baseline shape';
  end if;
  if not has_table_privilege('anon', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('anon', 'public.workspace_members', 'UPDATE')
     or not has_table_privilege('anon', 'public.workspace_members', 'DELETE')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'UPDATE') then
    raise exception 'postcondition: baseline grants not restored';
  end if;
  if exists (select 1 from pg_attribute t, aclexplode(t.attacl) a
              where t.attrelid = 'public.workspace_members'::regclass and t.attnum > 0) then
    raise exception 'postcondition: a column-level grant remains';
  end if;
end
$post$;
```

Known canonical-format detail: after `revoke update (role)`, `pg_attribute.attacl` for `role` may be an empty array rather than NULL. The catalog fingerprint records `raw_acl_null` per column, so AC-14 step 3 reports this exactly; an empty-versus-NULL difference with identical `aclexplode` results is reported to Codex as a finding with its effect (none on effective privileges), not silently accepted.

**7.9 Preferred safe recovery SQL and the failure-to-action table (PR-10).** `APP/supabase/candidates/security_r1_recovery_safe.sql`. It applies to exactly one failure class: a demonstrated compatibility failure caused by the R3 column restriction or the anonymous-ACL revocation, while the candidate policy and helper state are intact. **Executing it withdraws the R3 repair (column immutability) and the anonymous-ACL repair**; it keeps the new `wm_insert`, so F1 stays closed: anonymous INSERT is denied by RLS because `is_workspace_admin` is false when `auth.uid()` is null, and owner creation through UPDATE stays denied by the unchanged `wm_update` WITH CHECK. It cannot repair policy or helper drift, data changes or bootstrap errors, and its precondition refuses to run in those states.

```sql
-- security_r1_recovery_safe
-- Restores the pre-release-1 membership grants, keeps the release-1 wm_insert policy.
-- F1 (self-enrollment, direct owner creation) stays closed.
-- WITHDRAWS the R3 column-immutability repair and the anonymous-ACL repair.

do $pre$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- INV BEGIN
  -- (byte-identical INV block, I1 to I10)
  -- INV END
  -- The complete candidate state must be intact: wm_insert shape (forward Q1) and grants (forward Q2 to Q4).
  -- (forward Q1 to Q4 text, verbatim, with 'postcondition' replaced by 'recovery precondition')
end
$pre$;

revoke update (role) on public.workspace_members from authenticated;
grant update on public.workspace_members to authenticated;
grant insert, update, delete on public.workspace_members to anon;

do $post$
declare
  v_n int; v_txt text; v_cmd text; v_perm boolean; v_roles oid[]; v_qual text; v_wc text;
  v_md5 text; v_secdef boolean; v_owner text; v_cfg text; v_en text; v_def text;
  v_rls boolean; v_frc boolean; r record;
begin
  -- INV BEGIN
  -- (byte-identical INV block, I1 to I10)
  -- INV END
  -- R1. wm_insert still the candidate shape (forward Q1 text, verbatim).
  -- R2. Recovery ACL state: the baseline grants, no column-level grant, no PUBLIC grant.
  if not has_table_privilege('anon', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('anon', 'public.workspace_members', 'UPDATE')
     or not has_table_privilege('anon', 'public.workspace_members', 'DELETE')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'UPDATE')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'INSERT')
     or not has_table_privilege('authenticated', 'public.workspace_members', 'DELETE')
     or exists (select 1 from pg_attribute t, aclexplode(t.attacl) a where t.attrelid = 'public.workspace_members'::regclass and t.attnum > 0)
     or exists (select 1 from pg_class c, aclexplode(c.relacl) a where c.oid = 'public.workspace_members'::regclass and a.grantee = 0) then
    raise exception 'recovery postcondition: ACL state is not the baseline grants';
  end if;
end
$post$;
```

(As with the forward file, the plan abbreviates repeated blocks with comments; the files contain the full text and `inv-identical.test.ts` plus `recovery-blocks.test.ts` check the copies against their sources.)

**Failure-to-action table** (production; the same classification is rehearsed on BR in AC-14). Deadlines are the contract's (C B.7 production schedule): the T+5 set is due within 5 minutes of activation, the T+30 set within 30 minutes, the T+60 follow-up at 60 minutes; after a recovery, the same offsets from the recovery's activation.

| Class | Observed failure | Action | Authority |
|---|---|---|---|
| FC-1 | Pre-commit assertion failure (precondition, INV or postcondition raises) | None needed: the transaction aborts (atomicity proved in S2). Verify read-only that the catalog equals preflight and the ledger has no new row. Stop; report; any new candidate is a new Lane B decision. | Claude executes checks; Codex decides next candidate |
| FC-2 | Ambiguous or timed-out `apply_migration` response | The 6c terminal-status procedure before any classification: marker poll; then not applied (one retry permitted), applied, DDL applied with the ledger row missing (never re-applied; manual bookkeeping), or inconsistent (FC-5). | Claude |
| FC-2-HOLD | The original request is still running at the end of the poll window, marker visibility is not established, or the state is ambiguous after the window (6c steps 1, 2 and 4) | No retry and no termination; read-only observation continues; a Lane B decision is requested at once. | Codex (Lane B) |
| FC-3 | Compatibility failure of a legitimate client operation caused by the R3 column restriction or the anon ACL revocation (privilege error `42501` on `workspace_members` from a real application path, observed in logs or read-only checks), with INV and the candidate wm_insert shape verified intact by `state-classify.sql` | Execute `security_r1_recovery_safe.sql` (conditionally pre-approved in the release decision for this class only), recorded as withdrawing the R3 and anon-ACL repairs. Then the recovery verification below. | Claude, under the release decision's conditional approval |
| FC-4 | Compatibility failure caused by the new INSERT policy (a legitimate owner or admin addition denied, or an invitation path denied) | No automatic action: ACL restoration cannot fix it. Containment: none that reopens F1. Record, keep observing read-only, and request a new Lane B decision (forward fix or literal inverse with the five C B.7 contents). | Codex (Lane B) |
| FC-5 | Unexpected definition or ACL state beyond the expected diff, unauthorized access observed, row fingerprint mismatch not explained under 7.2, detector blocking finding, helper result change, new signup or invite error not explained by FC-3, or an inconsistent reconciliation | Containment: stop all further mutation and verification steps that could write; preserve evidence (captures, logs, receipts); notify Codex immediately; no recovery SQL (it would not repair these states and its precondition would refuse); the literal inverse only by a recorded Lane B decision; business data or backup restoration only with its own authorization (Lane C: irreversible loss). | Codex (Lane B); Frank for any restore |
| FC-6 | A verification set is not complete by its contractual deadline (connector unavailable, F-RO failures, any other cause) | Triggered **at the missed deadline itself**, with no automatic grace period (PR2-25): no mutation (the FC-3 conditional approval does not extend to this class); evidence preserved; Codex notified at once; read-only reads may continue as observation but never cure the trigger. Any extension of the window, or any action, is its own recorded Lane B decision. | Codex (Lane B) |
| FC-7 | Recovery itself fails (precondition refuses, or an assertion aborts it) | The recovery transaction aborts (atomicity proved in S2). The actual preserved state is **re-read and classified, not assumed** (PR2-25): `state-classify.sql`, the catalog fingerprint, the full ledger and binding query, and `fingerprint-all` and `fingerprint-keyed`, each against the recovery's immediate baseline B-REC. A refusal by the precondition means the state was already not the intact candidate state, so the classification is of what is actually there: `candidate` with the ledger and fingerprints equal to B-REC goes to FC-4; any other result (`baseline`, `recovery`, `other`, a ledger difference or a fingerprint difference) goes to FC-5. | Codex (Lane B) |

**Recovery verification (after any FC-3 recovery, on BR or PROD; PR2-25).** Distinct from the forward T+5 checks, because the forward privilege matrix must now fail by design and the ledger carries one more row:

- **Immediate baseline B-REC**, captured right before the recovery call (never a pre-suite, preflight or earlier state): complete catalog fingerprint, full ledger and `list_migrations`, `fingerprint-all` and `fingerprint-keyed`, detector and exception report, helper evaluation. On PROD, B-REC is captured under F-RO within the minutes before the call; on BR, inside the rehearsal's own quiescent window.
- **Expected ledger:** exactly B-REC's rows plus exactly one new row named `security_r1_recovery_safe`, bound by its own RAW_REC and STORED_REC with the 6c procedure (marker poll if ambiguous, version window, every existing row's md5 unchanged). Expected histories are kept separately: the **production expected history** PH is the 19 historical versions, the candidate row, and the recovery row only if FC-3 recovery ran in production (`EV/phase12/expected-history.json`, updated only by an applied production row); a BR history after rehearsals is B-REC plus one, never PH.
- **Expected DDL:** catalog equal to B-REC except the `workspace_members` ACL, which must equal the preflight (baseline) ACL; `wm_insert` keeps the candidate shape; the attacl NULL-versus-empty note of 7.8 reported if it occurs.
- **Recovery privilege matrix** (`APP/tests/security/sql/recovery-matrix.sql`; `has_table_privilege` for table privileges, the column functions only for SELECT, INSERT, UPDATE and REFERENCES): anon holds table INSERT, UPDATE, DELETE (baseline); authenticated holds table UPDATE; no column-level grant; `wm_insert` candidate shape; the F1 policy check as SQL-level cases (outsider self-insert under `set local role authenticated` and claims, inside a rolled-back transaction on BR only; on PROD the policy shape check only).
- **Preservation:** `fingerprint-all` and `fingerprint-keyed` equal B-REC under the 7.2 rule; detector 0 blocking; exception report both `present_unchanged`; helper evaluation equal to B-REC.
- **Observation:** the recovery's T+5, T+30 and T+60 sets, with the recovery matrix in place of the forward matrix and FC-6 applying at their deadlines.
- **Repository reconciliation:** a production-applied recovery is reconciled exactly like the forward migration: phase 12 step 7 moves `supabase/candidates/security_r1_recovery_safe.sql` to `supabase/migrations/<V_REC>_security_r1_recovery_safe.sql`, checks its SHA-256 against RAW_REC, and the rollout record carries V_REC, RAW_REC and STORED_REC. A rehearsal on BR is never reconciled into the repository.
- If recovery verification fails: FC-5.

AC-14 on BR rehearses: FC-3 recovery and its verification (T14.6, against its own B-REC), FC-7 (the S2 recovery probe followed by the re-read classification), and the inverse under a simulated Lane B decision (T14.3 to T14.5, each with its own immediate baseline and an append-exactly-one-row expectation).

**7.10 Backup evidence (Q19, C B.7 item 6), $0 (PR-10).** Read-only, recorded in `EV/phase07/backup.md` and re-read in preflight:

1. Plan and add-ons: `get_organization` (plan `pro`), `get_project`; whether point-in-time recovery is enabled (dashboard Database Backups page in Chrome through the extension, read-only; or the Management API `GET /v1/projects/{ref}/database/backups` through the 5b route, response filtered to non-secret fields: backup ids, status, inserted timestamps, physical or logical type, PITR flag and earliest restorable time).
2. Coverage from Supabase documentation (`search_docs` "database backups", "restore backup", "point in time recovery", "backups storage objects"), quoted with retrieval time: which data a Pro daily backup contains (expected: the whole Postgres database, which includes the `auth` and `public` schemas; Storage object files are not included in database backups), retention (expected 7 days on Pro), and restoration semantics (expected: a whole-project restore to the backup point, project downtime during restore, every change after the recovery point lost, no per-table restore).
3. **Usable recovery point.** The most recent backup with status completed is named by id and timestamp. Pass requires: completed within the 26 hours before activation; the documented coverage includes `auth` and `public`; restoration limitations recorded. The record also names what this database-only release needs from a restore: membership, workspace and Auth rows as of the recovery point, and states that any restore is its own Lane C decision (irreversible loss of later changes).
4. What cannot be verified read-only is stated as such (for example that a backup is restorable is not tested; no restore drill is run). "Schema export alone is not a data backup" (C B.7): if no completed data backup inside the window is confirmed, production activation stays blocked and the gap is reported.

**Files.** New SQL under `APP/tests/security/sql/` (`fingerprint-all.sql`, `fingerprint-keyed.sql`, `canon/membership-canon.sql`, `exceptions-bind.sql.tmpl`, `detector.sql.tmpl`, `exception-report.sql.tmpl`, `canon-cases.sql.tmpl`, `helper-eval.sql.tmpl`, `recovery-matrix.sql`, `falsification/F*.sql`), `APP/scripts/security/render-sql.mjs`, `compare-helpers.mjs`, `compare-fingerprints.mjs`, `APP/tests/security/canon-render.test.ts`, `recovery-blocks.test.ts`, and the two recovery artifacts under `APP/supabase/candidates/`. EV: `phase07/connector-probe/`, `f-ro.md` (selected form and evidence), `exceptions-bound.json`, `manifest-prod.json`, `falsification.md`, `canon-cases.txt`, `artifact-hashes.txt`, `backup.md`, production baselines after the branch probes (`prod-fp-baseline.json`, `prod-helpers-baseline.json`, `prod-detector-baseline.json`).
**ACs served.** AC-7, AC-10, AC-12, AC-14, C B.7 items 5, 6, 8.
**Exit evidence.** F-RO selected from branch evidence; exceptions bound and equal to C AC-12; CANON tests all distinct; production baseline detector 0 blocking and both exceptions `present_unchanged`; falsification table all as expected on BR; failure-to-action table and recovery verification checks written; backup recorded with a usable recovery point, or the gap stated.
**Owner, model.** Claude, Opus high (`model: "opus"`, effort high).
**Gate.** B: Codex reviews the detector, CANON, manifest, exception binding and the recovery table (C B.9 "historical non-owner authorization" row) in the security pass.
**Blocked by.** Drafting, the CANON local tests, the single-SELECT PROD catalog reads and the backup read are $0 now. 7.0 on BR, 7.6 and the BR half of 7.7 wait for the branch; every PROD capture that renders CANON or needs the canonical settings (exception binding, detector, exception report) and every PROD multi-statement capture (fingerprints, helper evaluation) waits for the F-RO selection from the branch probes (timeline order 14).

### Phase 8. Tests on the immutable candidate (D §4.8, C AC-1 to AC-14; PR-3, PR-4, PR-5, PR-7, PR-8, PR-14)

**Goal.** Run every acceptance criterion against BR with real Supabase-issued JWTs, PostgREST, and SQL as non-bypass roles, in the stage order of 0.8; freeze the candidate only after the provider rehearsal; record `npm run check` and `npm test` exit codes.

**Test runner layout (vitest).**

- `APP/vitest.security.config.ts` (security suites only): `include: ["tests/security/**/*.test.ts"]`, `exclude` the hermetic unit tests, `fileParallelism: false`, `sequence: { concurrent: false, shuffle: false }`, `testTimeout: 120000`, `bail: 0`, reporter `json`. `poolOptions.forks.singleFork` is not used (removed in Vitest 4; the installed version is 4.1.10). Vitest's own sequencer orders files by cached failures, duration or size, so the configuration is never relied on for file order (PR2-20): `run-suite.sh` runs **one file per awaited invocation** in the order of `tests/security/order.json`, and `assert-vitest-json.mjs` asserts the observed order. One test at a time inside a file follows from `sequence.concurrent: false`. AC-13's own parallelism is inside single tests (`Promise.all` of requests, or the two psql sessions of T13.4c), not across files.
- The default `vitest.config.ts` keeps `include: ["tests/**/*.test.ts"]`, and gains `exclude: ["tests/security/ac*.test.ts"]` so a plain `npm test` stays hermetic and never touches a network; the hermetic security unit tests (`inv-identical`, `canon-render`, `recovery-blocks`, `stored-form`) do run in plain `npm test`. The rollout record states that plain `npm test` is not security evidence.
- `APP/tests/security/_env.ts`: reads `~/.secrets/cabinetshop-io/sec-r1/{url,anon}` and the run manifest; refuses to load if `SEC_RUN` is unset, if the URL ref is PROD, or if `traffic.lock` exists; exports `SEC_PHASE` (`baseline` or `candidate`). Security suites do not use `skipIf`: under the security config a missing environment is a hard failure, so no case can be silently skipped.
- `APP/tests/security/_clients.ts`: `signIn(fixtureId)` uses `@supabase/supabase-js` `createClient(url, anon)` and `auth.signInWithPassword` with the password read from the secrets folder (API path; no browser); `rest(token)` issues raw `fetch` calls to `/rest/v1/...` so `Prefer` headers, status codes and PostgREST error codes are observed directly; every 2xx creation is appended to `<RUN>/created.jsonl`.
- `APP/tests/security/_verify.ts`: the independent privileged read. A branch-only verifier that queries PostgREST with the `service_role` key (read from `~/.secrets/cabinetshop-io/sec-r1-priv/service_role`), GET only, refusing if the URL is PROD; `rowByKey`, `assertNoRow`, `assertRowUnchanged(key, canonBefore)` (it reads raw columns and recomputes CANON locally with the same rule as 7.3, cross-checked once per run against the database CANON by `execute_sql`), and `assertNotMember`. Every denied case calls it for the target row and the related rows; an RLS-filtered empty result from the caller's own token is never accepted as evidence of denial.
- Suites: `ac01-baseline-f1.test.ts`, `ac02-membership-insert.test.ts`, `ac03-owner-invariant.test.ts`, `ac04-update-delete.test.ts`, `ac05-invites.test.ts`, `ac06-invite-consumption.test.ts`, `ac08-tenant-access.test.ts`, `ac09-platform-public.test.ts`, `ac13-concurrency.test.ts`. Test names start with the test id (for example `T2.3c`), and `tests/security/expected/<label>.json` lists every expected id per run label. SQL-level criteria (AC-1 catalog, AC-4 catalog, AC-7, AC-10, AC-11, AC-12, AC-14) run through `execute_sql` on `<BRANCH_REF>` with the files under `tests/security/sql/`, results saved to EV.
- `APP/scripts/security/run-suite.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"; cd "$APP"
label="${1:?label}"; phase="${2:?baseline|candidate}"; expect="${3:?expected-cases file}"; ev="${4:?EV dir}"
: "${SEC_RUN:?SEC_RUN}"
[ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1/traffic.lock" ]
files=()
while IFS= read -r f; do files+=("$f"); done < <(node -e 'const o=require(process.argv[1]);for(const f of o[process.argv[2]])console.log(f)' "$APP/tests/security/order.json" "$label")
[ "${#files[@]}" -gt 0 ]
: > "$ev/vitest-$label-order.txt"
i=0; failed=0
for f in "${files[@]}"; do
  i=$((i+1)); tag=$(printf '%02d' "$i")
  rc=0
  SEC_PHASE="$phase" npx vitest run "$f" --config vitest.security.config.ts --reporter=json \
    --outputFile="$ev/vitest-$label-$tag.json" > "$ev/vitest-$label-$tag.log" 2>&1 || rc=$?
  printf '%s\t%s\tvitest_exit=%s\tended=%s\n' "$tag" "$f" "$rc" "$(date -u +%FT%TZ)" >> "$ev/vitest-$label-order.txt"
  if [ "$rc" -ne 0 ]; then failed=1; break; fi
done
node scripts/security/assert-vitest-json.mjs --label "$label" --dir "$ev" --order "$ev/vitest-$label-order.txt" \
  --manifest-order "$APP/tests/security/order.json" --expect "$expect" > "$ev/vitest-$label-assert.txt"
[ "$failed" -eq 0 ]
```

Each invocation is awaited before the next starts, so no two suite files overlap. `assert-vitest-json.mjs` reads every `vitest-<label>-NN.json` in order and fails unless: each JSON contains exactly one test file, whose path equals the manifest entry at that position; the file-level `startTime` and `endTime` fields are present in every JSON (their absence fails, it is never inferred); each file's `startTime` is at or after the previous file's `endTime`; the number of JSON files equals the number of manifest entries (a stop at the first failure therefore fails the assertion); and the union of passed test ids equals the expected list exactly, with no pending, todo or skipped test.

**Stage procedures on BR (the 0.8 graph; each stage's entry state, cleanup authority, expected ledger, manifest and exit capture are those of the 0.8 table).**

- **S2 Pre-freeze provider rehearsal** (no fixtures; script `p08-s2.sh` plus the MCP calls it names):
  1. Entry: E-S2a (complete catalog capture) equal to E-PARITY; ledger equal to L-PARITY; SEED-ZERO; `auth.users` empty.
  2. 7.0 connector probes 1 to 5, including the error and cancellation cleanup proofs; F-RO selected and recorded in `EV/phase07/f-ro.md`.
  3. The 6d observations that need no candidate: the marker-visibility probe and P-PSQL.
  4. Forward atomicity probe: capture L-S2a; apply `probe_atomicity_forward.sql` as `probe_atomicity_forward_r1`; expect an error; re-capture: catalog equal to E-S2a and ledger equal to L-S2a. Both conditions are required.
  5. Capture E-S2b (must equal E-S2a). Baseline INV falsification A0, A1, A5, A6, A7, A14, A15, A16 and A17 (6e), each one aborting `do` statement through `execute_sql` (no ledger row; nothing persists); after each case a catalog capture must equal E-S2b. E-S2b is the capture taken immediately before the candidate application, and the last per-case comparison immediately precedes the apply.
  6. Apply the draft candidate bytes (placeholders filled under the ruling (b) gate; `emit-query.mjs` sent file, SHA recorded) as `security_r1_membership_insert_policy`, with T_before and T_after read around the call. Record: the assigned version and its precision; the stored `statements` array (`to_jsonb(statements)`, saved); `stmt_sha256`; whether the INV and rendering literals passed inside the migration route; the receipt envelope; the 6d ledger-and-DDL transaction observation. Run `stored-form.mjs` on the same bytes and require its STORED prediction to equal `stmt_sha256`; fix and re-hash `stored-form.mjs` until it does. Capture E-S2c and L-S2c (candidate state).
  7. With the draft candidate in place: apply `probe_atomicity_recovery.sql` and `probe_atomicity_inverse.sql`; each must leave the catalog equal to E-S2c and the ledger equal to L-S2c. The recovery probe is also the FC-7 rehearsal: after it, `state-classify.sql` is re-read and must return `candidate` with every INV sub-result passing.
  8. `reset_branch({"branch_id":"<BRANCH_ID>","migration_version":"20260714163421"})`, then V-RESET for LIFE-2. This observes the reset semantics before any fixture exists (ruling (d)). If V-RESET fails, S3 onward is blocked (0.8); no fixture is ever created on an unverified reset.
  9. If any of steps 4 to 7 required a change to the candidate bytes (rendering literal, explicit transaction, marker form) or to `stored-form.mjs`, steps 4 to 8 repeat with the changed bytes (from a fresh V-RESET state). The freeze is always of bytes whose last S2 pass was clean.
- **S3 Freeze**: `render-sql.mjs --check-no-placeholders` over every artifact (ruling (b)); hash forward, inverse, recovery and probe artifacts (`shasum -a 256 supabase/candidates/*.sql > EV/phase07/artifact-hashes.txt`); record RAW, TRANSFORM_V, TRANSFORM_SHA, STORED, the assignment rule and version precision, the transaction behavior and the ledger-and-DDL observation in `candidate-identity.md`; commit the candidate, the tests and the scripts on the branch with the exact-path script (0.4); record `CANDIDATE_SHA`.
- **S4 Fixtures**: entry checks of 0.8; `p08-lock.sh set maintenance S4`; RUN1 fixed; phase 3d step 5 allowlist (RUN1, seven rows); 3e key relay; seeding (`p05-seed.sh <RUN1> <EV> tests/security/fixtures/manifest.template.json`); V-HYG; M-SEED; P-SEED (diagnostic); LOCK-RELEASE with the S4 exit evidence.
- **S5 Baseline behavior** (`SEC_PHASE=baseline`, no LOCK, one file per vitest run): `run-suite.sh baseline-f1 ...` (5e), then `run-suite.sh baseline-behavior baseline ...`, which records the behaviors the contract says "must match the isolated baseline", each with a dedicated principal: AC-4 admin-on-admin (`adm-a2`) and self-demotion (`adm-sd`); AC-5 duplicate invite; AC-2 T2.7c's baseline status; **AC-9 (PR2-20)**: T9.1b recognized platform admin (`plat-b`: `rpc/platform_stats`, `GET shop_database`, `email_campaigns`, `platform_activity`), T9.1c mixed-case admin (`plat-mixed-b`: the same calls), T9.4b ghost allowlist (`plat-ghost-b` signs up with its allowlist address, then `rpc/is_platform_admin` and the T9.1 calls). Each baseline result (status, PostgREST error code, body shape with ids normalized) is saved to `EV/phase08/baseline/<test id>.json`; `compare-baseline.mjs` later compares the candidate results of T4.2, T5.4, T2.7i and T2.7j, T9.1 and T9.4 with them and writes `EV/phase08/baseline-comparison.md`, which is kept as release evidence. All created objects go to `created.jsonl`.
- **S6 Fixture restore**: `p08-lock.sh set maintenance S6`; `cleanup-fixtures.mjs --maintenance` removes every object in `created.jsonl` that is not a seed object, including `plat-ghost-b`'s Auth user and bootstrap workspace (its allowlist row stays); consumed principals are restored by privileged SQL to their manifest values (`adm-sd` back to `admin`; only `role` is written, so `joined_at` is preserved); R-CHECK; the CANON tests (7.3, rolled back) and the detector falsification F0 to F8 with the timestamp cases (7.6, each restored); R-CHECK again; `p08-lock.sh set quiescent S7`.
- **S7 Pre-apply captures** (LOCK `quiescent`, `pgrep` empty): the authoritative **P0** at quiescence immediately before the apply, with E0 (catalog), P0 (`fingerprint-all`, `fingerprint-keyed`), H0 (helper evaluation for every fixture and anon), D0 (detector and exception report on the branch manifest), L0 (full ledger and `list_migrations`) and `pg_stat` counters (supplemental), all inside one 10-minute window. P-SEED and R-CHECK are never substitutes for P0.
- **S8 Apply**: the frozen file through `apply_migration({"project_id":"<BRANCH_REF>","name":"security_r1_membership_insert_policy","query":"<sent file>"})`, sent SHA equal to RAW; the 6c terminal-status procedure if the response is ambiguous. Immediately after, before any sign-in or request: L1 and binding, E1, P1, H1, D1, `pg_stat` counters; T10.1 requires P0 = P1 for every table and column. Then LOCK-RELEASE (`p08-lock.sh release EV/phase08/s8-exit.json`).
- **S9 Candidate suites** (`SEC_PHASE=candidate`, no LOCK, one file per vitest run, in `order.json` order): ac01, ac02 (its setup signs up `inv-new2` and `plat-ghost2`), ac03, ac04, ac05, ac08, ac09, ac06 (confirmation-off cases, then the 5b-ii confirmation-on procedure), ac13, then AC-14 rehearsal last (it adds ledger rows; each rehearsal step takes its own immediate baseline, 7.9).
- **S10 Clean environment for blind acceptance**: `reset_branch({"branch_id":"<BRANCH_ID>","migration_version":"20260714163421"})`; V-RESET for LIFE-3 (ledger exactly 19 versions with equal statements; catalog equal to E-PARITY; the replayed seed removed once, by V-RESET only); `p08-lock.sh set maintenance S10`; RUN2 fixed; allowlist RUN2 (four rows); key relay re-checked; seeding of the pre-apply world (`p05-seed.sh <RUN2> <EV> tests/security/fixtures/manifest.world.json`); V-HYG; M-SEED; P-SEED (diagnostic); `p08-lock.sh set quiescent S10`; E0', P0', L0' at quiescence; apply the frozen candidate once (S8 procedure without its release step); L1', binding, E1', P1' (P0' = P1' required; E1' equal to E1); AC-1 ledger check (19 plus exactly one); `p08-lock.sh set maintenance T23` (permitted because the post-apply captures are saved). If V-RESET fails, phase 10 is blocked; no blind run starts on a non-baseline ledger. No later stage removes seed rows again; SEED-ZERO is asserted instead.

**AC to test-case map.** Principal names are fixture ids from phase 5. "Denied (RLS)" means PostgREST error code `42501` with message "new row violates row-level security policy"; "denied (privilege)" means `42501` "permission denied for table workspace_members" (or for a column); an UPDATE/DELETE "0 rows" denial is HTTP 200 with `[]` under `Prefer: return=representation`. **Every denied case is followed by an independent privileged read** (`_verify.ts`) of the target row and the related rows, comparing CANON before and after. "Fresh" means a target user created for that case only. Tool `REST` = vitest through PostgREST with a real branch JWT; `SQL` = `execute_sql` on BR; `SQL-PROD` = read-only on PROD in form F-RO.

| Test | AC | Principal | Request | Expected (candidate) | Tool |
|---|---|---|---|---|---|
| T1.1 | AC-1 | n/a | `list_branches`, `select version()`, Auth settings | project id, PG 17.x, settings recorded | SQL, API read |
| T1.2 | AC-1 | n/a | catalog fingerprint E0 on BR versus PROD (phase 4) | equal except declared seed removal | SQL, SQL-PROD |
| T1.3 | AC-1 | n/a | ledger L0 versus PROD and repo; L1 after apply | L0 = 19 versions; L1 = L0 plus exactly one `security_r1_membership_insert_policy` | SQL |
| T1.4 | AC-1 | out | decode access token claims (`iss`, `role`, `sub`) | `iss` = `https://<BRANCH_REF>.supabase.co/auth/v1`, `role` `authenticated` | REST |
| T1.5 | AC-1 | every SQL principal | `current_user`, `rolsuper`, `rolbypassrls`, table owner inside each SQL test | `authenticated` or `anon`; all three false | SQL |
| T1.6a to d | AC-1 | atk-owner-c, atk-admin-c, atk-member-c, atk-viewer-c | the 5e case 1 requests (self-insert into W-A with that role, `return=minimal`) | denied (RLS); privileged read: no row; helper: no authority in W-A | REST |
| T1.6e | AC-1 | atk-rep-c | the 5e case 2 request (`return=representation`) | denied (RLS); no row | REST |
| T1.6f | AC-1 | mem-a | the 5e case 3 request (fresh user as owner) | denied (RLS), as on the baseline; no row | REST |
| T2.1 | AC-2 | anon | `POST workspace_members` each of `owner`, `admin`, `member`, `viewer`; with a made-up user id and with a fresh real user id; `return=minimal` and `return=representation` | denied (privilege) `42501`; no row | REST |
| T2.2 | AC-2 | out | self-insert into W-A with role `owner`, `admin`, `member`, `viewer`, omitted, `null`, `""`, `Admin`, `superuser` (`return=minimal`) | each denied (RLS); no row; error code recorded per value | REST |
| T2.3a to d | AC-2 | out | insert a fresh user into W-A as `owner`, `admin`, `member`, `viewer` (one fresh target each) | denied (RLS) each; no row | REST |
| T2.4 | AC-2 | own-a | insert fresh users into W-A as `admin`, `member`, `viewer` | 201 each; rows present with those roles | REST |
| T2.5a to d | AC-2 | own-a | insert a fresh user into W-A as `owner`; insert fresh users into W-B as `admin`, `member`, `viewer` | denied (RLS) each | REST |
| T2.6a to g | AC-2 | adm-a | T2.4 and T2.5 with new fresh users | same outcomes | REST |
| T2.7a to d | AC-2 | mem-a | insert a fresh user into W-A as `owner`, `admin`, `member`, `viewer` | denied (RLS) each | REST |
| T2.7e to h | AC-2 | view-a | same as T2.7a to d | denied (RLS) each | REST |
| T2.7i, j | AC-2 | mem-a, view-a | **INSERT denial of self-promotion**: plain `POST` (no upsert) `{W-A, self, role:"admin"}` | candidate: denied (RLS) `42501` (WITH CHECK is evaluated before the unique check); own row unchanged; baseline status recorded in S5 (expected `23505`) | REST |
| T2.7k, l | AC-2 | mem-a, view-a | **upsert privilege denial, separately**: `POST ?on_conflict=workspace_id,user_id`, `Prefer: resolution=merge-duplicates`, `{W-A, self, role:"admin"}` | denied (privilege) because the update target includes key columns; own row unchanged; reported as privilege evidence, not as INSERT-authorization evidence | REST |
| T2.8a to h | AC-2 | dual | insert fresh users into W-B as `admin`, `member`, `viewer` (allowed); fresh user into W-B as `owner`; fresh user into W-A as `member`; fresh user into W-E as `member`; fresh user into W-A as `owner`; self into W-E | W-B non-owner 201 each; every other case denied (RLS) | REST |
| T2.9a to d | AC-2 | inv-new2 (after its own sign-up in the ac02 setup; invited W-A member) | self-insert into W-E; self-insert into W-B; plain `POST` own W-A row with role `admin`; insert a fresh user into W-A as `member` | denied (RLS) each; own W-A row stays `member` | REST |
| T2.10a to c | AC-2 | inv-exist | insert a fresh user into W-E as `member`; self-insert into W-A as `viewer`; fresh user into W-A | W-E 201; both W-A cases denied (RLS); invite still pending | REST |
| T2.11a to f | AC-2 | plat, plat-mixed | self-insert into W-A as `owner` and `member`; insert a fresh user into W-A | denied (RLS) each | REST |
| T2.12a to c | AC-2 | plat-ghost2 (after its own sign-up in the ac02 setup) | self-insert into W-B; fresh user into W-B; fresh user into its own bootstrap workspace as `member` | W-B cases denied (RLS); own bootstrap workspace 201 (ordinary bootstrap rights) | REST |
| T2.13a to c | AC-2 | adm-a, own-a, out | bulk `POST` arrays: `[fresh member in W-A, fresh member in W-B]` (adm-a, own-a); `[self member in W-A, self member in W-B]` (out) | whole request denied; no row persists | REST |
| T2.14 | AC-2 | adm-a | `POST ?on_conflict=workspace_id,user_id` merge-duplicates, existing key `{W-A, mem-a, role:"viewer"}` | denied (privilege); `mem-a` row unchanged; status and message recorded | REST |
| T2.15 | AC-2 | adm-a | merge-duplicates with a fresh key `{W-A, fresh, role:"member"}` | recorded; expected denied (privilege) because the update target list is planned regardless of conflict; no row | REST |
| T2.16 | AC-2 | adm-a | merge-duplicates with key values equal to stored values plus `role` | denied (privilege); no change | REST |
| T2.17 | AC-2 | adm-a, out | `Prefer: resolution=ignore-duplicates` existing key (adm-a) and fresh key (out, self into W-A) | adm-a: no change to the existing row; out: denied (RLS), no row | REST |
| T2.18 | AC-2 | n/a | PostgREST version from `GET /rest/v1/` OpenAPI `info.version` and the `Server` header | recorded | REST |
| T2.19 | AC-2 | out, anon | GraphQL `POST /graphql/v1` `insertIntoworkspace_membersCollection` self into W-A, if `pg_graphql` is enabled (6f) | denied, no row; or "not exposed" recorded | REST |
| T2.20a to f | AC-2 | adm-a, own-a, out | PostgREST `PUT /rest/v1/workspace_members?workspace_id=eq.<ws>&user_id=eq.<key>` full body: existing key `mem-a` with `role:"viewer"` (adm-a, own-a); fresh key with `role:"member"` (adm-a); self key into W-A with `role:"owner"` (out); and the same as `POST ?columns=workspace_id,user_id,role&on_conflict=workspace_id,user_id` and with `Prefer: missing=default` | denied (privilege or RLS, recorded) each; no row created or changed | REST |
| T3.1 | AC-3 | fresh-u1 | Auth sign-up without invite | exactly 1 workspace with `owner_id` = uid and 1 owner membership matching | REST then SQL |
| T3.2 | AC-3 | fresh-u1 | re-sign-in twice; membership read; repeat `POST workspace_members` owner self | owner count stays 1; insert denied | REST, SQL |
| T3.3 | AC-3 | own-a | `POST /rest/v1/workspaces {name, slug, owner_id:self}` | 201; trigger creates exactly 1 owner membership | REST, SQL |
| T3.4 | AC-3 | own-a | `POST /rest/v1/workspaces {owner_id: own-b}` | denied (RLS `ws_insert`) | REST |
| T3.5 | AC-3 | own-a, adm-a, mem-a, view-a, own-b, dual, out, inv-exist, plat, plat-mixed | direct owner insert into each workspace the principal belongs to and into W-A; `PATCH workspace_members?role=eq.owner` set `role=admin`; PATCH a non-owner row `role=owner`; `DELETE` an owner row; `PATCH workspaces?id=eq.<own ws>` `{owner_id: other}` | inserts denied; owner-row PATCH and DELETE 0 rows; promotion to owner denied (RLS WITH CHECK) or 0 rows; `owner_id` unchanged by privileged read | REST, SQL |
| T3.6 | AC-3 | anon | owner operations: `POST` owner row; `PATCH` role to owner; `DELETE` owner row; `PATCH workspaces owner_id` | membership operations denied (privilege); workspace PATCH denied or 0 rows (recorded); nothing changed | REST |
| T4.1 | AC-4 | own-a, adm-a | `PATCH workspace_members?workspace_id=eq.W-A&user_id=eq.<fresh>` `{role}` to admin, member, viewer with `Prefer: return=representation` | 200, body is the updated row with the new role | REST |
| T4.2 | AC-4 | adm-a on `adm-a2`; `adm-sd` on self | change another admin's role; self-demotion admin to member | equal to the baseline result recorded in S5 | REST |
| T4.3 | AC-4 | mem-a, view-a, out, plat | role PATCH on a W-A non-owner row | 200 `[]`; row unchanged | REST |
| T4.4 | AC-4 | own-a, adm-a, mem-a, view-a, own-b, dual, out, inv-exist, plat, plat-mixed, anon | PATCH each immutable column separately (`{workspace_id:<other ws>}`, `{user_id:<fresh>}`, `{joined_at:"2020-01-01T00:00:00Z"}`, `{invited_email:"x@example.com"}`) on (a) a W-A non-owner row and (b) the principal's own row where it has one | denied (privilege) each; every field unchanged | REST |
| T4.5 | AC-4 | own-a, adm-a, mem-a | combined payloads: `role` plus each immutable column (four requests) and `role` plus all four | denied (privilege) each; role unchanged (atomic) | REST |
| T4.6 | AC-4 | own-a, adm-a | `DELETE` a W-A non-owner row (`del-1` to `del-4`) | 204 or 200; row gone | REST |
| T4.7 | AC-4 | mem-a, view-a, out, plat; own-a | DELETE a W-A non-owner row (`del-5`, `del-6`); own-a DELETE the owner row | 0 rows; unchanged | REST |
| T4.8 | AC-4 | anon | `POST`, `PATCH`, `DELETE` on `workspace_members` | denied (privilege) `42501` | REST |
| T4.9 | AC-4 | n/a | `has_table_privilege` for anon and authenticated over SELECT, INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER and MAINTAIN; `has_column_privilege` per column and `has_any_column_privilege` only for SELECT, INSERT, UPDATE and REFERENCES (never DELETE, PR2-18); `aclexplode` table and column ACLs; PUBLIC; inherited-role paths (`pg_has_role`) | anon: no INSERT, UPDATE or DELETE at table or column level, SELECT kept; authenticated: UPDATE on `role` only; no PUBLIC grant | SQL |
| T5.1 | AC-5 | own-a, adm-a | `POST /rest/v1/workspace_invites` admin, member, viewer; `DELETE ?id=eq.<id>` | 201; delete removes | REST |
| T5.2 | AC-5 | mem-a, view-a, out | create invite in W-A; delete an existing W-A invite | denied (RLS); 0 rows | REST |
| T5.3 | AC-5 | own-a | invite role `owner`; role `superuser` | denied (check constraint `23514` or RLS); recorded | REST |
| T5.4 | AC-5 | own-a | second invite same `(W-A, email)` | same as baseline (`23505`) | REST |
| T5.5 | AC-5 | own-a; inv-exist; out | `GET workspace_invites?workspace_id=eq.W-A` | own-a sees pending; inv-exist sees only its own invite; out sees `[]` | REST |
| T5.6 | AC-5 | own-a | `PATCH workspace_invites?id=eq.<id>` `{role:"admin"}` | 0 rows or denied; unchanged | REST |
| T6.1 | AC-6 | fresh-i-admin, fresh-i-member, fresh-i-viewer | own-a invites each role; each signs up | membership role equals invite; invite rows gone; unrelated invites unchanged (keyed fingerprint); no new workspace | REST, SQL |
| T6.2 | AC-6 | inv-new | invites W-A member and W-B admin; sign-up | both memberships with those roles | REST, SQL |
| T6.3 | AC-6 | fresh-i-case | invite `Test-Claude+<RUN>-Case@Example.com`; sign up lower case | membership created | REST, SQL |
| T6.4 | AC-6 | fresh-i-race | two parallel `signUp` with the same invited email | one account; membership once; no partial consumption | REST, SQL |
| T6.5 | AC-6 | fresh-i-dup | invites `X+<RUN>@example.com` and `x+<RUN>@example.com` in W-A (unique key is case-sensitive) | recorded; expected sign-up failure atomically (duplicate primary key in the trigger) with no membership, no workspace, invites intact | REST, SQL |
| T6.6 | AC-6 | squat and fresh invited addresses per variant | confirmation-off variant, then the 5b-ii confirmation-on procedure: invite then sign-up; record (1) membership time by SQL immediately after sign-up, (2) `signInWithPassword` before confirmation, (3) `GET workspaces?id=eq.W-A` with any session obtained | three facts recorded per variant, with the configuration used (public sign-up with default mailer, Send Email sink hook, or admin-generated unconfirmed user); no passing claim of verified-email security | REST, SQL, API config |
| T6.7 | AC-6 | inv-exist | sign in after invite exists | invite remains pending, no W-A membership | REST, SQL |
| T7.1 | AC-7 | every fixture and anon | `helper-eval.sql.tmpl` against W-A, W-B, W-E, unrelated UUID, before (H0) and after (H1) | H0 = H1; values follow the C AC-7 table; dual = member in W-A, admin in W-B | SQL |
| T7.2 | AC-7 | five production members and anon | `helper-eval` on PROD at preflight and +5 min | identical sets | SQL-PROD |
| T8.1 | AC-8 | out (after each failed T2.2) | `GET projects?workspace_id=eq.W-A`, clients, invoices, purchase_orders; `rpc/workspace_member_emails {ws:W-A}`; `POST/PATCH/DELETE projects` in W-A; `PATCH workspaces?id=eq.W-A`; `POST workspace_invites` W-A | `[]`; RPC returns no emails; writes denied or 0 rows | REST |
| T8.2 | AC-8 | own-a, adm-a, mem-a, view-a | read, insert, update, delete on projects, clients, invoices, purchase_orders | owner/admin all; member no delete (0 rows); viewer read only | REST |
| T8.3 | AC-8 | adm-a, mem-a, view-a | job_templates write; messages insert as self and as another author; messages delete; activity PATCH and DELETE; viewer feedback insert | templates admin-only; message author must be caller, admin can delete; activity no client UPDATE/DELETE; viewer feedback allowed | REST |
| T8.4 | AC-8 | dual | insert W-B project with a W-A `client_id`; PATCH a W-A project to W-B | foreign-reference insert denied by `enforce_same_workspace`; PATCH result recorded as residual F4 (not a pass) | REST |
| T9.1 | AC-9 | plat, plat-mixed | `rpc/platform_stats`; `GET shop_database`, `email_campaigns`, `platform_activity` | equal to the S5 baseline results T9.1b (`plat-b`) and T9.1c (`plat-mixed-b`) under `compare-baseline.mjs` (allowed for a recognized admin; the mixed-case result equal to its own baseline, whatever it is) | REST |
| T9.2 | AC-9 | own-a, mem-a, out | same calls | denied or empty, as baseline | REST |
| T9.3 | AC-9 | plat | `GET workspace_members?workspace_id=eq.W-A`, insert into W-A | no bypass | REST |
| T9.4 | AC-9 | plat-ghost | sign up with the ghost allowlist email; `rpc/is_platform_admin` and the T9.1 calls | equal to the S5 baseline result T9.4b (`plat-ghost-b`) | REST |
| T9.1b, T9.1c | AC-9 (baseline, S5) | plat-b, plat-mixed-b | the T9.1 calls under `SEC_PHASE=baseline` | recorded as the baseline for T9.1 | REST |
| T9.4b | AC-9 (baseline, S5) | plat-ghost-b | the T9.4 sign-up and calls under `SEC_PHASE=baseline` | recorded as the baseline for T9.4; the identity is removed in S6 | REST |
| T9.5 | AC-9 | anon | `rpc/submit_contact` and `rpc/submit_early_access` with fresh synthetic email; direct `POST shop_database`, `platform_admins`, `platform_activity` | RPCs succeed; direct writes denied (RLS) | REST |
| T9.6 | AC-9 | anon, out | `rpc/add_owner_as_member`, `rpc/handle_new_user` | error (trigger functions cannot be called directly or not exposed); no membership | REST |
| T10.1 | AC-10 | n/a | P0 versus P1 (S7 versus S8, quiescent, no traffic between) | identical for every table and column (complete fingerprint authoritative) | SQL |
| T10.2 | AC-10 | n/a | PROD preflight versus +5 min, +60 min | identical, or every full-row difference explained under the 7.2 rule (exact changed columns plus correlated activity); unexplained fails | SQL-PROD |
| T11.1 | AC-11 | n/a | static scan (6b) | only DDL, grants, read-only assertions | file |
| T11.2 | AC-11 | n/a | indirect-write exclusion (6f): event-trigger bodies and called routines dispositioned; P0 versus P1 complete fingerprints; `pg_stat` deltas recorded as supplemental | no write in `public` or `auth` attributable to the apply; counters never used alone | SQL |
| T11.3 | AC-11 | n/a | ledger L0 versus L1 row md5; binding query | exactly one new row; existing rows unchanged; `stmt_sha256` = STORED; sent SHA = RAW | SQL |
| T12.1 | AC-12 | n/a | detector and exception report on BR; falsification F0 to F8 (7.6); CANON tests (7.3) | as tables 7.6 and 7.3 | SQL |
| T12.2 | AC-12 | n/a | PROD detector and exception report at preflight, +5, +60 min | 0 blocking; both `present_unchanged` | SQL-PROD |
| T13.1 | AC-13 | out | 10 parallel self-inserts into W-A | all denied; 0 rows | REST |
| T13.2 | AC-13 | own-a, adm-a | 6 parallel authorized additions of distinct fresh users | all succeed; exact count | REST |
| T13.3 | AC-13 | race-mem-k (k = 1 to 10), own-a | **same key**: own-a `DELETE workspace_members?workspace_id=eq.W-A&user_id=eq.<race-mem-k>` raced against race-mem-k `POST {W-A, self, member}` (`return=minimal`), started within 5 ms of each other, alternating which is sent first | no committed row created by race-mem-k's insert; final state is "row absent" in every iteration; per iteration the request start and end times, statuses and the final privileged read are recorded as ordering evidence | REST |
| T13.4a | AC-13 | race-out-k (k = 1 to 5), own-a | **outsider self-insert racing an admin delete**: race-out-k `POST {W-A, self, member}` (`return=minimal`) raced against own-a's `DELETE` of `del-race-k`'s W-A row, started within 5 ms of each other, alternating which is sent first | the self-insert is **denied (RLS) in every iteration** (a member or outsider is never an administrator in any snapshot); the delete succeeds; the privileged read shows no race-out-k row; timings recorded | REST |
| T13.4b | AC-13 | race-adm-k (k = 1 to 5), own-a | **previously authorized admin, REST (supplementary ordering evidence)**: own-a deletes race-adm-k's admin row while race-adm-k POSTs `{W-A, self, admin}` (plain POST); the request start and end times of both are recorded | accepted outcomes: `23505` (the insert met the committed row), denied (RLS) (the insert's snapshot followed the delete's commit), or a committed re-enrollment as `admin` only when the insert request was sent before the delete response was received (overlap); a committed row whose insert request started after the delete response completed fails; no outcome may create an `owner` row; every final state recorded by privileged read | REST |
| T13.4c | AC-13 | race-adm-sql-k (k = 1 to 6), own-a | **previously authorized admin, controlled ordering (authoritative), SQL through P-PSQL on BR**: two psql sessions, each `set local role authenticated` with that principal's claims. **O1, authorization before revocation** (k = 1 to 3): session R (own-a) `begin; delete from public.workspace_members where workspace_id = '<W-A>' and user_id = '<race-adm-sql-k>' returning pg_current_xact_id(), clock_timestamp();` and leaves the transaction open; session A (race-adm-sql-k) `begin; select pg_current_xact_id(), statement_timestamp(), public.is_workspace_admin('<W-A>');` then `insert into public.workspace_members(workspace_id, user_id, role) values ('<W-A>', '<race-adm-sql-k>', 'admin')`; a third, privileged read records A waiting on R's transaction (`pg_stat_activity.wait_event_type = 'Lock'`, `pg_locks` on R's transaction id); R reads `clock_timestamp()` and commits; A's insert completes; A reads `clock_timestamp()` and commits. **O2, request after committed revocation** (k = 4 to 6): R deletes and commits first (commit time recorded); then A begins and inserts | **O1**: the committed row is **accepted** as the normal transaction-order behavior AC-13 permits ("Transactions already authorized before a concurrent revocation may have normal transaction-order behavior") only with the recorded ordering: A's insert `statement_timestamp()` earlier than R's pre-commit clock, the lock wait on R's transaction observed, and the policy check passed under that snapshot; **O2**: denied (RLS) `42501`, no row. Any other outcome, or an O1 committed row without that ordering evidence, fails. No locking and no stronger revocation semantics are added in this release (that would need a scope amendment) | SQL (psql) |
| T13.5 | AC-13 | own-a, adm-a | concurrent role PATCH on the same row | final state one of the two values; recorded order | REST |
| T13.6 | AC-13 | adm-a, own-b | parallel merge-duplicates upserts attempting owner creation and key reassignment | all denied; no extra owner | REST |
| T14.1 | AC-14 | n/a | E-pre captured (catalog plus replayable DDL export from `pg_policies` and ACLs) | hash recorded | SQL |
| T14.2 | AC-14 | n/a | candidate already applied (S8); F1 subset T1.6a, T2.2, T4.4 (own-a) | pass | SQL, REST |
| T14.3 | AC-14 | n/a | immediate baseline B-T14.3 (catalog, data fingerprints, ledger); `apply_migration` name `security_r1_inverse_literal` (simulated Lane B on BR), then E2 | E2 = E0 (with the attacl NULL/empty note of 7.8 reported); ledger = B-T14.3 plus exactly that one row; data fingerprints equal to B-T14.3 | SQL |
| T14.4 | AC-14 | atk-owner-r (rehearsal outsider) | T1.6a under the inverse | F1 reopened (201) on synthetic fixtures; row verified and removed | REST |
| T14.5 | AC-14 | n/a | immediate baseline B-T14.5; re-apply the candidate (name `security_r1_membership_insert_policy_reapply`), then the F1 subset | pass; ledger = B-T14.5 plus exactly that one row; data fingerprints equal to B-T14.5 before the F1 subset runs | SQL, REST |
| T14.6 | AC-14 | atk-member-r, own-a | FC-3 rehearsal: immediate baseline B-REC (7.9); `apply_migration` name `security_r1_recovery_safe`; then the 7.9 recovery verification against B-REC (ledger B-REC plus exactly one row, expected DDL, recovery matrix, preservation equal to B-REC) before any behavior check; then T1.6a and T2.2 still denied; T4.4 (own-a) now allowed (R3 withdrawn) on a synthetic row, restored afterwards; T2.4 still allowed | F1 closed; the recovery verification passes against its own baseline | SQL, REST |

(`atk-owner-r` and `atk-member-r` are created in the ac13 suite setup for AC-14 only. T13.4c fallback: if P-PSQL is unavailable, O1 and O2 run as two parallel `execute_sql` calls on BR, R's string being `begin; set local role authenticated; <claims>; delete ... returning pg_current_xact_id(), clock_timestamp(); select pg_sleep(3), clock_timestamp(); commit;` and A's string sent about one second later with the same returned transaction ids and timestamps; the same ordering evidence decides the classification. If neither route can produce O1, that is recorded and AC-13 is blocked until Codex rules; the admin-race oracle is never relaxed to pass.)

**Repository checks (C B.7 item 7).** Script `APP/scripts/security/p08-repo-checks.sh`, run in the candidate worktree, which phase 10 step 1 creates **before** these checks (the worktree preparation is the first step of the checks, not a later phase):

```bash
#!/usr/bin/env bash
set -euo pipefail
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"
sha="${1:?CANDIDATE_SHA}"; ev="${2:?EV phase08 dir}"
W="/private/tmp/claude-501/sec-r1-app"
[ -d "$W" ] || git -C "$APP" worktree add "$W" "$sha"
cd "$W"
[ "$(git rev-parse HEAD)" = "$sha" ]
{ node --version; npm --version; git rev-parse HEAD; } > "$ev/runtime.txt"
bash "$APP/scripts/security/write-env-local.sh" "$W"     # writes .env.local for BR (umask 077), values never echoed
git check-ignore -q .env.local
npm ci > "$ev/npm-ci.log" 2>&1
npx next --version >> "$ev/runtime.txt"
rc=0; npm run check > "$ev/npm-check.log" 2>&1 || rc=$?; echo "npm_run_check_exit=$rc" >> "$ev/exit-codes.txt"
rt=0; npm test > "$ev/npm-test.log" 2>&1 || rt=$?; echo "npm_test_exit=$rt" >> "$ev/exit-codes.txt"
printf 'NEXT_PUBLIC_SUPABASE_URL host=%s (branch, not production)\n' "$(sed 's#https://##; s#\..*##' "$HOME/.secrets/cabinetshop-io/sec-r1/url")" >> "$ev/exit-codes.txt"
[ "$rc" -eq 0 ] && [ "$rt" -eq 0 ]
```

The configuration line records only the branch ref (not secret) to prove a non-production configuration. Security evidence comes only from `run-suite.sh` runs; the plain `npm test` result is the hermetic suite, including `inv-identical`, `canon-render`, `recovery-blocks` and `stored-form`.

**Files.** `APP/vitest.security.config.ts`, the `vitest.config.ts` exclude line, the nine suites, `_env.ts`, `_clients.ts`, `_verify.ts`, `tests/security/order.json`, `tests/security/expected/*.json`, `APP/scripts/security/run-suite.sh`, `assert-vitest-json.mjs`, `p08-s2.sh`, `p08-lock.sh`, `p08-repo-checks.sh`, `write-env-local.sh`, `compare-baseline.mjs`, `branch-seed-remove.sh`, `branch-seed-zero.sql`, `inv-placeholders.sql`, `probe_marker_visibility.sql`; EV `phase08/*` (vitest JSON and logs per label, connector and atomicity probe results, rehearsal receipt and stored array, captures E0 to E2, P0, P1, H0, H1, D0, D1, L0, L1, binding, pg_stat counters, runtime and exit codes, V-RESET results).
**ACs served.** AC-1 to AC-14.
**Exit evidence.** Every expected case id executed and passed per `assert-vitest-json.mjs` (no skips, exact count); every SQL row recorded with its expected outcome; V-RESET passed after both resets; `npm_run_check_exit=0`, `npm_test_exit=0`; CANDIDATE_SHA and RAW, TRANSFORM_SHA and STORED recorded.
**Owner, model.** Claude, Opus medium (`model: "opus"`).
**Gate.** A (execution within the approved plan); results feed the B gates in phases 9 to 11.
**Blocked by.** Branch creation, phases 4 and 5 exits. Test files and scripts can be written at $0.

### Phase 9. Two security passes on the same candidate (D §4.9, C B.8)

**Goal.** Claude's pass and Codex's separate adversarial pass, both bound to the frozen CANDIDATE_SHA and RAW.

**Steps.**

1. Claude's pass (subagent started with `model: "fable"`, effort high): covers each bullet of C B.8 "Claude's pass must cover", using the phase 6 inventory, phase 8 evidence and the SQL artifacts. Output `SPINE/work/reviews/2026-11-xx-cabinetshop-security-r1-claude-security-pass.md`, listing CANDIDATE_SHA, RAW, every claim with its evidence file, and every residual risk (C B.8 "Residual risks").
2. Codex's pass: fresh context, read-only, through DISPATCH (0.9), model named and effort verified:

```bash
#!/usr/bin/env bash
# APP/scripts/security/p09-codex-pass.sh
set -euo pipefail
ev="${1:?EV phase09 dir}"; cand="${2:?CANDIDATE_SHA}"; raw="${3:?RAW}"
APP="/Users/franklujan/Crafted & Company/Code/cabinetshop-io"
bash "$APP/scripts/security/codex-dispatch.sh" "$APP" sec-r1-codex-security-pass read-only \
  "$ev/codex-security-brief.md" "$cand $raw" "$ev" "$cand"
```

The pass counts only if DISPATCH exits 0: the worker's recorded child status is 0, the run header shows `model: gpt-6-astra` and `reasoning effort: high`, and the final message is present, contains `BOUND: <CANDIDATE_SHA> <RAW>` and ends with the dispatch nonce. An absent, truncated or unbound result is a failed pass, never a partial one; it is re-run under a new name. There is no fallback without `-m` (ruling (c)). The brief carries: contract path and hash, CANDIDATE_SHA, the forward, inverse, recovery and probe files and hashes, RAW, TRANSFORM_SHA and STORED with the S2 rehearsal evidence (including the ledger-and-DDL transaction observation and the marker-visibility result), the INV falsification results, the path inventory and event-trigger review, the catalog captures, CANON and its tests, the detector template and falsification SQL, the failure-to-action table, the clean-bootstrap procedure and teardown script of 10B (for review before it runs), and the bullet list of C B.8 "Codex's separate pass must cover". It does not carry Claude's security pass or Claude's conclusions. Codex may request branch evidence by name; Claude runs any SQL Codex writes verbatim on BR (SELECT only) and returns raw results only (independent-audit route). Output saved verbatim to `SPINE/work/reviews/2026-11-xx-cabinetshop-security-r1-codex-security-pass.md`.

**Invalidation rules.**

| Change | Evidence invalidated | Renewed checks |
|---|---|---|
| Any byte of the forward candidate | candidate identity, every result from S2 step 3 onward, both passes, blind acceptance | S2 with the new bytes; re-freeze; S4 to S10; both passes on the new hash; new blind acceptance |
| Inverse or recovery artifact | AC-14 results, its atomicity probe, artifact hashes | S2 step 4 for that artifact; T14.1 to T14.6; Codex re-review of that artifact |
| `stored-form.mjs` | TRANSFORM_SHA, STORED, every binding check | S2 step 3 rule check; binding re-computed |
| CANON fragment or a template | AC-12 evidence, exception binding, production baseline | CANON tests, 7.6 falsification, production baseline re-run; Codex re-review |
| Test file or script only | the ACs that file serves | re-run those suites with the same stage discipline; Codex told which results were renewed |
| Fixture manifest or seed | every REST result | re-seed and re-run the full REST suite |
| PROD drift found at preflight (policies, grants, roles, functions, triggers, membership rows) | the affected approval (C B.7 schedule) | stop; report; new decision |

**Files.** `APP/scripts/security/p09-codex-pass.sh`, `APP/scripts/security/codex-dispatch.sh` (0.9); EV `phase09/codex-security-brief.md`, the DISPATCH record files (`*.dispatch.txt`, `*.config-model.txt`, `*.config-effort.txt`, `*.brief.sent.md`, `*.log`, `*.last.md`), `codex-security-pass.md`; the two review records in SPINE.
**ACs served.** C B.8; inputs to C B.7 item 9.
**Exit evidence.** Both pass records exist, cite the same CANDIDATE_SHA and RAW, and every finding is dispositioned (fixed under the invalidation rules, or accepted as residual with Codex's agreement).
**Owner, model.** Claude (Fable high) and Codex (`-m gpt-6-astra`, effort high).
**Gate.** B (Codex).
**Blocked by.** S3 freeze. Claude's pass on the SQL alone can start at $0 after phase 6.

### Phase 10. Fresh blind acceptance, Codex-directed and Claude-executed (D §4.10, C B.7, acceptance-testing pattern; PR-13, RQ-5; PR2-22, ruling (a))

**Goal.** A fresh Codex context designs and judges acceptance of the database criteria and the unchanged application against BR, from the contract alone, without Claude's walkthrough or results. The installed worker forbids every write to an external service and authorizes network use for reads only, and a disposable branch is still an external service (ruling (a)). So Codex never writes: it authors the cases, scripts and expected outcomes; Claude runs them verbatim as application principals and returns raw evidence with no conclusions; Codex evaluates (CDCE). Privileged hidden-state reads stay a separate read-only exchange. Then (10B) the clean-bootstrap rehearsal.

**Steps.**

1. Pinned local production build of the unchanged app (`d85c7e6` runtime, on the candidate branch which differs from it only by migrations, scripts, tests and docs). The worktree already exists from the phase 8 repository checks (`p08-repo-checks.sh`); script `APP/scripts/security/p10-app-start.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail
sha="${1:?CANDIDATE_SHA}"; ev="${2:?EV phase10 dir}"
W="/private/tmp/claude-501/sec-r1-app"; cd "$W"
[ "$(git rev-parse HEAD)" = "$sha" ]
[ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1/traffic.lock" ]
git diff --stat d85c7e6 "$sha" -- src > "$ev/src-diff-vs-d85c7e6.txt"; [ ! -s "$ev/src-diff-vs-d85c7e6.txt" ]
git check-ignore -q .env.local
npm run build > "$ev/next-build.log" 2>&1
PORT=3100 nohup npm run start > "$ev/next-start.log" 2>&1 &
echo $! > "$ev/next.pid"
for i in $(seq 1 40); do code=$(curl -s -o /dev/null -w '%{http_code}' http://localhost:3100/sign-in || true); [ "$code" = 200 ] && break; sleep 0.5; done
echo "$code" > "$ev/readiness.txt"; [ "$code" = 200 ]
```

2. **Blind repository (no Claude results).** `APP/scripts/security/p10-blind-repo.sh <k>` builds `/private/tmp/claude-501/sec-r1-blind-<k>` as a new git repository whose only content is: the contract (byte-identical to `CONTRACT`, hash checked); `ENVIRONMENT.md` (branch ref, REST base URL, app URL `http://localhost:3100`, CANDIDATE_SHA and RAW, the fixture ids, roles, emails and workspace names of the RUNs in force, the executor helper API of step 5, the permitted actions and the evidence format); and the unchanged application source from `git archive d85c7e6 -- src package.json` for route discovery. It contains no plan, test, EV file, review record, key, password or path to either; the script asserts this with a search for `service_role`, `sec-r1-priv`, `eyJ`, `sb_secret_`, `docs/superpowers` and this plan's file name, which must find nothing. Every blind worker run uses `-r` on this repository, so the worktree Codex sees holds nothing else.
3. **Read-only worker probes before dispatch** (DISPATCH mode `net`, one probe brief each; outputs under `EV/phase10/probes/`): **P-NET**: the guardrail text the worker reports and the sandbox and network settings as reported; a GET to `http://localhost:3100/sign-in` and to `https://<BRANCH_REF>.supabase.co/rest/v1/` with the anon key read from `~/.secrets/cabinetshop-io/sec-r1/anon` (status only). **P-CRED**: the worker can read the anon key file (byte length only) and `sec-r1/` holds no `service_role` file (the key lives in `~/.secrets/cabinetshop-io/sec-r1-priv/`, mode 700, never named in a brief). **P-WEBKIT**: Playwright WebKit (`webkit-2370` in `~/Library/Caches/ms-playwright`) and the Chromium headless shell (`chromium_headless_shell-1234`, `--single-process --no-zygote --disable-gpu`), through the node and playwright-core bundled in ChatGPT.app, headless and unattended as proven 2026-10-31 per `acceptance-testing.md`: load `http://localhost:3100/sign-in` and report `navigator.userAgent`. **There is no write probe**: the round 2 P-WRITE-AUTH sign-up is removed (PR2-22, ruling (a)).
4. **Authoring run (CDCE part 1).** DISPATCH mode `write` (the workspace-write sandbox with network off; its writes stay inside its own worktree, so nothing external is written), on the blind repository, brief `EV/phase10/blind-author-brief-<k>.md` shaped per `acceptance-testing.md` (Blind brief standard; Browser and device matrix). Codex returns, as files under `cdce/` in its worktree: `cases.md` (every case with its contract clause and the expected outcome derived from the contract alone: database and REST criteria AC-2, AC-3, AC-4, AC-5, AC-6, AC-8, and the journeys sign-up, invited sign-up, membership administration on `/app/team`, workspace switching for `dual`, and role-appropriate access for owner, admin, member and viewer); `mutations/*.ts` (scripts using `@supabase/supabase-js` as application principals: anon, or a fixture session obtained through the helper `session(<fixture id>)`); `journeys/*.spec.ts` (Playwright journeys for the Chromium headless shell and WebKit at 375x812 and 1280x800, signed-in contexts through the helper `contextFor(<fixture id>, <engine>, <viewport>)`); `audit/*.sql` (read-only SELECTs for hidden state under `AUDIT-SQL <n>` headers, including the database readback of every mutation case); and a final message bound with `BOUND: <CANDIDATE_SHA> <RAW> <RUN>`. The helper API (`APP/scripts/security/cdce/helpers.mjs`, described in `ENVIRONMENT.md`) is the only way the scripts reach credentials, so no script contains or receives a password or key value.
5. **Execution (CDCE part 2), by Claude, verbatim.** `APP/scripts/security/p10-cdce-exec.sh <k> <EV>` (refuses while LOCK exists, and unless the URL's ref is BR):
   - saves `codex-worker diff sec-r1-blind-<k>-author`, copies `cdce/` out of the worker's worktree, records the SHA-256 of every file, and runs a **mechanical refusal lint that never edits**: a script that references the PROD ref, `sec-r1-priv`, `service_role`, a host other than `localhost:3100` and `<BRANCH_REF>.supabase.co`, Vercel, or a raw credential pattern is not run and is returned to Codex as refused; nothing else is judged;
   - runs every mutation script with the node of the pinned app worktree, resolving `@supabase/supabase-js` from that worktree's `node_modules` (the app's own dependency; nothing is installed), as the application principal the script names: `session(id)` reads the fixture's password file, calls `signInWithPassword` and hands the script only the client; the helper has no service-role client;
   - runs every journey with Playwright (the ChatGPT.app bundled playwright-core; Chromium headless shell and WebKit; both widths; a freshly launched browser per run), with signed-in contexts created **API-first**: `contextFor` signs in through `signInWithPassword`, produces the exact `@supabase/ssr` cookie names and values with `createServerClient` and an in-memory cookie adapter, and adds them with `context.addCookies` for origin `http://localhost:3100` only, so no credential is typed into any form; **recording on**: HAR, a screenshot at every step, and console logs. Raw HAR files go to `~/.secrets/cabinetshop-io/sec-r1-priv/<RUN>/har/` (mode 600); the copy saved to EV and given to Codex has the `Cookie`, `Set-Cookie`, `Authorization` and `apikey` headers and every `access_token`, `refresh_token` and `password` field replaced by `<redacted len=N>` (`cdce/redact-har.mjs`), and the script fails if a redacted copy still matches `eyJ[A-Za-z0-9_-]{10,}` or `sb_`;
   - runs each `AUDIT-SQL` block verbatim on BR with `execute_sql` (SELECT only: a block containing a write statement is not run and is returned as refused), recording the query text as run, its SHA-256, the project ref, the database `now()` and the raw result;
   - writes no conclusion: the returned bundle `EV/phase10/raw-<k>/` holds stdout, stderr, exit codes, JSON results, redacted HARs, screenshots, console logs and audit results, each timestamped, plus a manifest of what was run and what was refused.
6. **Evaluation run (CDCE part 3).** The raw bundle is committed into the blind repository as `raw/` (a commit in that scratch repository only), and a fresh worker run (DISPATCH mode `read-only`, name `sec-r1-blind-<k>-eval`) evaluates it against `cases.md` and the contract, returning a verdict bound with `BOUND: <CANDIDATE_SHA> <RAW> <RUN>`. It may name follow-up `AUDIT-SQL` blocks or follow-up mutation or journey scripts; those go through steps 5 and 6 again under fresh names with the previous artifacts staged as inputs (`resume` is not relied on, per `codex-worker.md`).
7. **Codex's own read-only portion.** In a DISPATCH mode `net` run, Codex may itself run read-only journeys in Playwright WebKit and Chromium against the pinned build (unauthenticated page loads, rendering and navigation, and REST GETs with the anon key): no sign-up, no sign-in form, no write. This is additional to, never a substitute for, the executed journeys.
8. **Credential-form journeys (the sign-up form, the sign-in form, and invited sign-up through the sign-up form).** These journeys type a synthetic password into the app's own form. The standing-requests pattern covers "Test a public form on a preview (contact, apply, lead, request)", which carries no credential, and for signing in to the app under test it establishes the session "through a CLI or API path where one exists". The registry row "App test identities and preview credentials" defines the only browser-entry exception for a credential: a synthetic test credential "entered at that app's own sign-in form when no CLI or API path exists", with all of its conditions. Here an API path exists (step 5), and the exception names neither testing the form itself nor sign-up. Neither text covers these journeys, so they are **held pending a recorded Lane B decision**; this plan does not create an exception. The API sign-up and API sign-in cases (Auth behavior) and every journey after sign-in run in full. While the form journeys are held, independent browser coverage of sign-up and invited sign-up through the application is missing, so **the release holds** on it (C B.7 lists signup and invited signup among the journeys), and rollout record item 10 states the hold.
9. **What Codex must not receive**: Claude's phase 8 results, logs or expected-outcome notes beyond the contract; Claude's security pass; this plan or its test table; the `service_role` key or its path; any password or key value; production credentials or sessions.
10. **T23 (RUN2 to RUN3) and R-BLIND (RUN3 to RUN4)** run exactly as defined in 0.8: under LOCK `maintenance`, with the run's consumable fixtures (`manifest.consumable.json`) created in maintenance mode, ending with R-CHECK and LOCK-RELEASE, and never starting test traffic themselves. Blind run 1 uses {RUN2, RUN3}; blind run 2 uses {RUN2, RUN4}.
11. **Dispatch per run** (model named, effort verified, results bound):

```bash
#!/usr/bin/env bash
# APP/scripts/security/p10-blind-run.sh <k> <EV phase10 dir> <CANDIDATE_SHA> <RAW> <RUN>
set -euo pipefail
k="${1:?run}"; ev="${2:?EV}"; cand="${3:?CANDIDATE_SHA}"; raw="${4:?RAW}"; run="${5:?RUN}"
S="/Users/franklujan/Crafted & Company/Code/cabinetshop-io/scripts/security"
repo="/private/tmp/claude-501/sec-r1-blind-$k"
[ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1/service_role" ]
bash "$S/p10-blind-repo.sh" "$k"
bash "$S/codex-dispatch.sh" "$repo" "sec-r1-blind-$k-author" write "$ev/blind-author-brief-$k.md" "$cand $raw $run" "$ev"
bash "$S/p10-cdce-exec.sh" "$k" "$ev"
bash "$S/p10-blind-repo.sh" --add-raw "$k" "$ev/raw-$k"
bash "$S/codex-dispatch.sh" "$repo" "sec-r1-blind-$k-eval" read-only "$ev/blind-eval-brief-$k.md" "$cand $raw $run" "$ev"
```

12. **WebKit (RQ-5, as amended by ruling (a)).** WebKit coverage is required: the executed journeys of step 5 run WebKit, and Codex's own read-only portion of step 7 runs WebKit in the unattended lane. If either fails, Claude records the exact failure and tries the supported alternatives in order (WebKit with the browser cache path given explicitly; then the real Safari through `safaridriver`, whose one-time `safaridriver --enable` is an admin step listed at the top of a brief as a Needs-from-Frank line only after the probes are recorded), and the release **holds** on the missing engine. No waiver is assumed; only a Codex ruling recorded in the release decision can change that.
13. **Supplementary device coverage** (never the gate): desktop Chrome through the Claude in Chrome extension and iPhone Safari through the iOS Simulator (`iPhone 17 Pro`, booted, `open_url` `http://localhost:3100/sign-in`), run by a fresh Claude subagent (`model: "sonnet"`, effort low) given only `ENVIRONMENT.md` and `cases.md`. Neither engine can receive injected session cookies without a session token passing through a tool argument, which the secrets rule forbids, so supplementary coverage is limited to unauthenticated pages; signed-in supplementary journeys are held under the same pending Lane B decision as step 8.
14. **Release hold rule.** Missing independent mutation coverage (an authored mutation case not executed, refused without a Codex-authored replacement, or lacking its audit readback) or missing independent browser coverage (an engine, width, run or journey not executed, including the held credential-form journeys) holds the release. Save verbatim outputs into `EV/phase10/` and stop the server by its recorded PID (`kill "$(cat "$ev/next.pid")"`).

**10B. Clean-bootstrap rehearsal of the reconciled repository with real Auth (stage S12; PR-7).** Runs after both blind runs are saved (it is the last use of the branch, so nothing has to be restored after it), and before the rollout record.

1. **Route facts first, read-only.** The MCP offers `reset_branch` ("Resets migrations of a development branch. Any untracked data or schema changes will be lost"; optional `migration_version`) and `rebase_branch` ("run any newer migrations from production onto this branch"). Both replay a migration source the provider controls; S2 records whether `reset_branch` replays the production ledger or the branch ledger. Neither applies the repository files, so neither is a clean bootstrap of the reconciled repository. `search_docs` ("reset branch", "branch migrations source", "reset to empty") is read again; if the docs document a reset to an empty database (no migrations), that reset is used in step 3 in place of the teardown, and the record cites the doc.
2. **Teardown script review.** `APP/scripts/security/branch-teardown-app.sql` is generated from E-PARITY by `scripts/security/gen-teardown.mjs`: it drops, in reverse dependency order, exactly the objects the 19 repository migrations create (every `public` table, view, function and trigger they define, the trigger `on_auth_user_created` on `auth.users`), deletes all `auth.users` rows of synthetic RUNs (after `cleanup-fixtures.mjs --all`), and deletes all rows of `supabase_migrations.schema_migrations`. It never drops the `public` schema, provider-owned objects, extensions, or default ACLs. The script and its generator are in the phase 9 Codex brief; it runs only after Codex's security pass has reviewed it. It refuses unless `current_database()` is on BR (`select` of the branch ref from the connection's project is checked by the MCP `project_id` argument, and the script's first statement asserts that `public.platform_admins` contains only synthetic rows).
3. **Teardown and empty-state check** (`execute_sql` on BR only): run the teardown in one transaction; then require: no relation, function or trigger from the E-PARITY application list remains; no non-provider trigger on `auth.users`; `supabase_migrations.schema_migrations` empty; and the provider state preserved: schema ACLs, default ACLs, extensions with versions, event triggers and role settings equal to E-PARITY. Any difference blocks 10B.
4. **Apply the reconciled repository in order with real Auth** (RUNCB; LIFE-CB begins with the teardown): for each of the 19 files in filename order, `apply_migration({"project_id":"<BRANCH_REF>","name":"<the filename without its version prefix and .sql, which is the production ledger name>","query":"<exact file bytes>"})` with the sent file's SHA-256 equal to the repository file's; the first failure aborts the rehearsal (no further file). Each provider-assigned version is recorded against the repository version in `EV/phase10B/version-map.md` (declared difference: the clean-bootstrap ledger carries provider-assigned versions, not the repository versions; names and stored statements must match the repository files under `stored-form.mjs`). Immediately after `20260408181156_invites_and_platform_admin.sql` applies, the next call is SEED-REMOVE for LIFE-CB (the real seed rows exist only between those two calls, with no key relayed for RUNCB and no client exposed).
5. **Compare** the resulting catalog with E-PARITY (the production-replay catalog): policies, functions, triggers, constraints, columns, views and effective privileges must be equal; provider default grants are compared, not assumed. Every difference is listed with its cause or fails.
6. **Candidate on the clean bootstrap, with its own complete fixture manifest, captures and ledger expectation (PR2-19).** Nothing is inherited from S4 to S10.
   - **Manifest** `APP/tests/security/fixtures/manifest.cleanboot.json`: `own-a` (owner W-A by bootstrap), `adm-a`, `mem-a`, `view-a` (invited into W-A), `out` (outsider), `atk-owner-cbb`, `atk-admin-cbb`, `atk-member-cbb`, `atk-viewer-cbb` (baseline F1 reproduction, one dedicated outsider per role variant), `atk-owner-cbc`, `atk-admin-cbc`, `atk-member-cbc`, `atk-viewer-cbc` (candidate denial, one per role variant), `fresh-cb-1` to `fresh-cb-8` (targets for T2.4, T3.1, T4.1 and T4.4), `inv-cb` (invited W-A member for T6.1, no account at seeding), and the RUNCB allowlist rows of 3d step 5 (four rows). Seeding under LOCK `maintenance` (`p05-seed.sh <RUNCB> <EV> tests/security/fixtures/manifest.cleanboot.json`); V-HYG for {RUNCB}; M-SEED against this manifest; P-SEED (diagnostic); LOCK-RELEASE.
   - **Baseline F1 on the clean bootstrap**: `run-suite.sh cleanboot-baseline baseline tests/security/expected/cleanboot-baseline.json` (the 5e case 1 requests with the four `-cbb` attackers; each row verified by privileged read and removed).
   - LOCK `maintenance`; cleanup and R-CHECK; LOCK `quiescent`. **Pre-apply captures at quiescence**: E-CB0, P-CB0, H-CB0, D-CB0 (detector on the clean-bootstrap manifest), L-CB0. **Expected L-CB0** (version-map aware): exactly 19 rows, all applied through `apply_migration` in step 4, whose names equal the 19 reconciled repository names in filename order and whose versions are the provider-assigned versions of `version-map.md` (not the repository versions), with stored statements equal to `stored-form.mjs` applied to each repository file, and no other row (`compare-ledgers.mjs --version-map EV/phase10B/version-map.md --expect-count 19`).
   - **Apply the frozen candidate** (S8 procedure: sent SHA = RAW; the 6c pass conditions; INV and preconditions must pass on the clean bootstrap). **Post-apply captures immediately**, before any sign-in: L-CB1, binding, E-CB1, P-CB1, H-CB1, D-CB1. Expected L-CB1 = L-CB0 plus exactly one row named `security_r1_membership_insert_policy`; P-CB0 = P-CB1; H-CB0 = H-CB1. LOCK-RELEASE.
   - **Real-Auth checks** through `run-suite.sh cleanboot candidate tests/security/expected/cleanboot.json`: T1.6a to d with the four `-cbc` attackers, T2.2, T2.4, T3.1, T4.1, T4.4 (own-a), T6.1 with `inv-cb`, T7.1 for the seeded principals.
7. **Result.** `EV/phase10B/clean-bootstrap.md`: teardown SHA, empty-state check, version map, catalog comparison, L-CB0 and L-CB1 against their expectations, the candidate binding on the clean ledger, P-CB0 = P-CB1, and the baseline and candidate test results. A failure in steps 3 to 6 blocks release acceptance (coverage-gap table: clean bootstrap is not an accepted gap) and is reported to Codex with the evidence; the upgrade rehearsal (S7 to S10) remains separate evidence and is not substituted.

**Files.** EV `phase10/probes/`, `blind-author-brief-<k>.md`, `blind-eval-brief-<k>.md`, `raw-<k>/`, the DISPATCH record files, the `ENVIRONMENT.md` copies, the supplementary device record; `phase10B/*`; `APP/scripts/security/p10-app-start.sh`, `p10-blind-repo.sh`, `p10-cdce-exec.sh`, `p10-blind-run.sh`, `cdce/helpers.mjs`, `cdce/redact-har.mjs`, `gen-teardown.mjs`, `branch-teardown-app.sql`; `APP/tests/security/fixtures/manifest.world.json`, `manifest.consumable.json`, `manifest.cleanboot.json`; `APP/tests/security/expected/cleanboot-baseline.json`, `cleanboot.json`.
**ACs served.** C B.7 item 10; AC-2 to AC-8 independent confirmation; AC-1 and C B.6 clean-bootstrap rehearsal.
**Exit evidence.** Probes recorded; for each of the two independent runs separated by R-BLIND: Codex's authored cases and scripts with their hashes, Claude's raw execution bundle (no conclusions), the audit exchanges, and Codex's evaluation verdict accepted by DISPATCH and bound to CANDIDATE_SHA, RAW and the RUN; Chromium and WebKit at both widths; the held credential-form journeys stated with the pending Lane B decision; supplementary records saved; 10B passed.
**Owner, model.** Claude dispatches (Sonnet low for brief and blind-repository assembly, `model: "sonnet"`) and executes CDCE (Opus medium, `model: "opus"`); Codex authors and evaluates (DISPATCH, `-m gpt-6-astra`, effort high verified); 10B Opus medium (`model: "opus"`).
**Gate.** B (release gate input).
**Blocked by.** Phases 8 and 9. Brief drafting and probe briefs are $0.

### Phase 11. Rollout record and release gate (D §4.11, C B.7)

**Goal.** Assemble the eleven B.7 items, define preflight drift checks, timed verification, the failure-to-action table and recovery verification; request Codex's separate Lane B release decision before execution.

**Record file.** `SPINE/work/reviews/2026-11-xx-cabinetshop-security-r1-rollout-record.md`. Template:

```markdown
# CabinetShop.io security repair release 1: rollout record
Target: Supabase project ibarpcoigmpnicljeyzu (Postgres <version>), database-only. No Vercel, no app deploy, no push to main.

1. Contract: round 2, sha256 25c7b02e61a7ce2f098e9610dd401ff612e0fb0076d26f26976ddfd8f100ac0e; challenge <path>; dispositions and Lane B decision <DECISION path>.
2. Approved implementation plan: <plan path>, sha256 <hash>, Codex plan approval <path>; plan review round 1 <path>.
3. Candidate: CANDIDATE_SHA <sha> on security/release-1-membership-policy; file supabase/candidates/security_r1_membership_insert_policy.sql; migration name security_r1_membership_insert_policy; version: provider-assigned at execution (rule observed on branch in S2: <rule>); RAW sha256 <hash>; transformation stored-form.mjs <TRANSFORM_V>, sha256 <TRANSFORM_SHA>; STORED sha256 <hash>; transaction behavior <observed>; exact SQL (inline); later filename-only bookkeeping commit BOOKKEEPING_SHA <sha> (filled after phase 12).
4. Target identity: project ref, org, server_version; baseline catalog fingerprint sha256 <hash>; ACL baseline <hash>; Auth configuration fingerprint (Q1 values, non-secret) <hash or "unknown: <reason>">.
5. Forward, safe-recovery and literal-inverse SQL, inline, with sha256 each; atomicity probe results for all three; failure-to-action table (7.9).
6. Backup: type, PITR flag, retention, most recent completed backup <id, timestamp>, coverage (schemas included; Storage objects excluded), restoration semantics and limitations, source and read time; what is not verifiable read-only.
7. Checks: npm run check exit <n>, npm test exit <n>, node <v>, next <v>, configuration: branch <ref> (non-production); security suites: per label, expected count and executed count.
8. Real-database acceptance: AC-1..AC-14 table with result and evidence path; upgrade rehearsal (S7 to S10) and clean bootstrap (10B) separately; preservation (AC-10) summary with every explained difference; AC-12: "zero blocking membership findings; two unchanged historical provenance exceptions" with both rows listed.
9. Security passes: Claude <path>; Codex <path>; finding dispositions.
10. Fresh Codex blind acceptance: <paths>, engines, widths, runs, R-BLIND evidence, audit exchanges, gaps (WebKit status stated).
11. Timed production verification: executor Claude; preflight window; activation time; +5, +30, +60 results; logs; failure classes and actions; recovery verification if used.
Carried: Q6 (Vercel ownership and Git link) as an app-release blocker; F2 and F4 to F7 and the invitation and platform identity risks as unresolved.
```

**Preflight drift checks (within 15 minutes before activation, all read-only on PROD in form F-RO where multi-statement).**

1. `catalog-fingerprint.sql` equals the phase 4 production capture (complete, including columns, views, schema ACLs, extensions, event triggers and their function md5, role settings, default ACLs).
2. The candidate's preconditions hold, checked by `state-classify.sql` (INV I1 to I10 and P1, P2 as one SELECT returning `baseline` with every sub-result).
3. `list_migrations` and the full ledger query equal the 19-version baseline (statements hashes equal); no other new version.
4. `fingerprint-all.sql` and `fingerprint-keyed.sql` (P-pre), `detector-prod.sql` (0 blocking), `exception-report.sql` (both `present_unchanged`), `helper-eval` for the five members and anon (H-pre). Every result passes the F-RO envelope rule; a missing or failed result blocks activation.
5. Logs for the last 24 h (Q20 baseline):

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__query_logs({"project_id":"ibarpcoigmpnicljeyzu","sql":"select source, count(*) as n from logs where (source = 'postgres_logs' and log_attributes['error_severity'] in ('ERROR','FATAL','PANIC')) or (source = 'edge_logs' and toInt32OrZero(log_attributes['response.status_code']) >= 500) group by source","iso_timestamp_start":"<now-24h>","iso_timestamp_end":"<now>"})
```

(The first run is `select distinct source from logs` to confirm the source and attribute names; the query above is adjusted to the observed names and saved verbatim.)
6. Candidate identity: `shasum -a 256` of the candidate file equals RAW; `git rev-parse HEAD` on the branch equals CANDIDATE_SHA; `stored-form.mjs` SHA equals TRANSFORM_SHA.
7. Backup: a completed backup inside the 26 hours before activation, re-read (7.10).
8. Branch status (still within authorization, or already deleted with evidence saved).
9. Reconciliation readiness (6c step 1): `select pg_has_role(current_user, 'pg_read_all_stats', 'MEMBER')` on PROD, single read-only SELECT. If false, a timed-out activation is classified FC-2-HOLD at once; the release decision is told this before activation.

Any drift invalidates the affected approval (C B.7 schedule) and stops activation.

**Timed verification (forward state).**

| When | Checks (PROD, read-only) | Pass |
|---|---|---|
| T+5 min | catalog fingerprint (expected diff: exactly the candidate's policy and ACL changes); T4.9 privilege matrix on PROD; `helper-eval` (H-post vs H-pre); detector and exception report; `fingerprint-all` and `fingerprint-keyed` (P-post vs P-pre, 7.2 rule); ledger and binding query | all equal or exactly the expected diff; 0 blocking; both exceptions unchanged |
| T+30 min | `query_logs` for Auth, PostgREST and Postgres errors since activation versus the 24 h baseline, including any `42501` on `workspace_members` (FC-3 signal); read-only application checks where an existing authorized session is available (Frank's Chrome session read-only per standing requests: page loads of `/app`, Team page lists members, no submit); serving deployment and Vercel configuration unchanged versus preflight (`get_deployment` on the serving deployment id) | no new error class; reads work |
| T+60 min | detector, exception report, fingerprints and log review again | 0 blocking; no new errors |

Each set is due at its contractual deadline (activation + 5, + 30 and + 60 minutes); a set not complete at its deadline is FC-6 at that moment, with no grace period. After a recovery, the recovery verification of 7.9 replaces this table, against B-REC, with the same deadline rule counted from the recovery's activation.

**Failure handling.** The failure-to-action table in 7.9 is the only recovery doctrine. The contract's rollback triggers map to it: unexpected definition or ACL state, unauthorized access, loss of existing-member access (helper change), row fingerprint mismatch not explained under 7.2: FC-5; a newly introduced signup or invite error: FC-3 if it is a `42501` from the column restriction or anon revocation with the candidate state intact, otherwise FC-4 (policy-caused) or FC-5; failure to finish a window by its contractual deadline: FC-6, at the deadline. The release decision is asked to grant a conditional approval of `security_r1_recovery_safe.sql` for FC-3 only; FC-4 to FC-7 need a new Lane B decision. The literal inverse runs on PROD only after a recorded Lane B decision with the five contents in C B.7. No business data or backup restoration without its own authorization.

**Release request.** The record, the frozen candidate and all evidence go to a fresh Codex context for the Lane B release decision through DISPATCH (`codex-dispatch.sh <APP> sec-r1-release-decision read-only <brief> "<CANDIDATE_SHA> <RAW> <STORED>" <EV phase11> <CANDIDATE_SHA>`); the decision counts only if DISPATCH exits 0, is saved verbatim to `SPINE/work/reviews/2026-11-xx-cabinetshop-security-r1-release-decision.md`, and binds to CANDIDATE_SHA, RAW and STORED. The brief states the production expected history PH (7.9), the FC-6 deadlines, the reconciliation readiness of preflight item 9, and every held item (the credential-form journeys of phase 10 step 8 unless a recorded Lane B decision has resolved them).

**Files.** The rollout record, the release decision record, EV `phase11/preflight-*.json`.
**ACs served.** C B.7 all eleven items; AC-7, AC-10, AC-12 production halves.
**Exit evidence.** Codex release decision APPROVED for the exact SHA, RAW and STORED, with the FC-3 conditional approval stated or withheld.
**Owner, model.** Claude, Fable high (`model: "fable"`); Codex (`-m gpt-6-astra`, effort high).
**Gate.** B (Codex release approval).
**Blocked by.** Phases 8 to 10 (including 10B); Q19 backup evidence (blocks activation if unresolved); WebKit coverage (holds release if missing).

### Phase 12. Execution, observation and cleanup (D §4.12)

**Goal.** After release approval, apply only the approved migration to PROD, complete the observation windows, preserve evidence, delete the branch within its authorization, and close the records in both repositories.

**Steps.**

1. Preflight (phase 11 list) within 15 minutes; record start and end UTC.
2. Record `T_before = now()` from PROD (single-statement `select now()`), then the single production call:

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__apply_migration({"project_id":"ibarpcoigmpnicljeyzu","name":"security_r1_membership_insert_policy","query":"<exact bytes of EV/phase12/sent/security_r1_membership_insert_policy.sql>"})
```

The sent file is produced by `emit-query.mjs` from the candidate file at CANDIDATE_SHA and checked equal to RAW before sending; the response is saved verbatim as `EV/phase12/receipt-apply.json` with local send and receive times. Then `T_after = now()`, the full ledger query and the binding query; record the assigned version `<V>`.
3. If the response is ambiguous or timed out: FC-2, the 6c terminal-status procedure (marker poll, then classification) before anything else; no retry until the original request's terminal status is established; a still-running or ambiguous request is FC-2-HOLD.
4. T+5, T+30, T+60 checks (phase 11 table), each saved to `EV/phase12/`.
5. On any failure: classify by the 7.9 table and take only that class's action; FC-3 recovery runs through `apply_migration` with name `security_r1_recovery_safe` and its own sent file, receipt, marker poll and binding, preceded by B-REC and followed by the recovery verification against B-REC; every other class stops and goes to Codex. `EV/phase12/expected-history.json` (PH) changes only when a candidate or recovery row is actually applied in production.
6. Branch cleanup (Claude owns it; within the authorization, whichever comes first: evidence saved and release observed, or `T0 + 60 h`):

```text
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__delete_branch({"branch_id":"<BRANCH_ID>"})
mcp__e4279b55-80b7-42af-81c5-997712a62bf3__list_branches({"project_id":"ibarpcoigmpnicljeyzu"})   # expect []
```

```bash
#!/usr/bin/env bash
# APP/scripts/security/p12-secrets-cleanup.sh
set -euo pipefail
rm -rf "$HOME/.secrets/cabinetshop-io/sec-r1" "$HOME/.secrets/cabinetshop-io/sec-r1-priv"
[ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1" ] && [ ! -e "$HOME/.secrets/cabinetshop-io/sec-r1-priv" ]
git -C "/Users/franklujan/Crafted & Company/Code/cabinetshop-io" worktree remove --force /private/tmp/claude-501/sec-r1-app 2>/dev/null || true
```

The branch is never merged (`merge_branch` is not called at any point). Final cost read from the org usage page (Chrome, read-only) at deletion and again after the billing-data delay noted in `price.md`; recorded against the $2 cap in `EV/phase12/cost.md`. The scheduled reminder from 3c is deleted once the branch is gone.
7. Repository bookkeeping on the working branch (exact-path script `APP/scripts/security/p12-bookkeeping.sh`; every artifact applied in production is reconciled, PR2-25):

```bash
#!/usr/bin/env bash
set -euo pipefail
cd "/Users/franklujan/Crafted & Company/Code/cabinetshop-io"
V="${1:?assigned version, or the 6c manual version}"; raw="${2:?RAW}"; vrec="${3:-}"; rawrec="${4:-}"
[ -z "$(git diff --cached --name-only)" ]
src=(supabase/candidates/security_r1_membership_insert_policy.sql)
dst=("supabase/migrations/${V}_security_r1_membership_insert_policy.sql")
sums=("$raw")
if [ -n "$vrec" ]; then
  src+=(supabase/candidates/security_r1_recovery_safe.sql)
  dst+=("supabase/migrations/${vrec}_security_r1_recovery_safe.sql")
  sums+=("${rawrec:?RAW_REC}")
fi
paths=("${src[@]}" "${dst[@]}")
undo() {
  git restore --staged -- "${paths[@]}" 2>/dev/null || true
  i=0
  while [ "$i" -lt "${#src[@]}" ]; do
    if [ -e "${dst[$i]}" ] && [ ! -e "${src[$i]}" ]; then mv -- "${dst[$i]}" "${src[$i]}"; fi
    i=$((i+1))
  done
}
trap undo ERR
i=0
while [ "$i" -lt "${#src[@]}" ]; do
  [ ! -e "${dst[$i]}" ]
  git mv -- "${src[$i]}" "${dst[$i]}"
  [ "$(shasum -a 256 "${dst[$i]}" | awk '{print $1}')" = "${sums[$i]}" ]
  i=$((i+1))
done
diff <(git diff --cached --name-only --no-renames | sort) <(printf '%s\n' "${paths[@]}" | sort)
git -c user.email=franklujan@gmail.com -c user.name="Frank Lujan" commit -m "Security r1: record applied production migration(s) under provider-assigned version(s) $V${vrec:+ and $vrec}

Filename-only bookkeeping; SQL bytes unchanged (sha256 checked per file).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>" -- "${paths[@]}"
trap - ERR
git diff --cached --quiet
git rev-parse HEAD
```

The printed SHA is BOOKKEEPING_SHA, recorded with CANDIDATE_SHA in the rollout record. When the forward apply fell in the 6c "DDL applied, ledger missing" class, `V` is the 6c manual version and the rollout record labels it "manual, no provider ledger row". When FC-3 recovery ran in production, `V_REC` and RAW_REC are passed so the recovery artifact is reconciled in the same commit with its assigned version and hash; a recovery that never ran in production is not moved. The staged set must equal the enumerated paths exactly, and the trap, disarmed after the commit, touches only those paths. Then the deploy-hook evidence is refreshed (0.4) and, only if it shows no deploy trigger for a non-`main` push, `git push origin security/release-1-membership-policy`. Merging the branch into `main` is not part of this release (guarded branch; separate Lane B with its own record).
8. Records: rollout record completed (item 11 and BOOKKEEPING_SHA); board file `SPINE/work/board/<thread slug>.md` (the open thread for this work, today `cabinetshop-io-resume-audit.md` unless the board README names another) upserted with the three-part closing report (global item 9); spine commit of named paths only (EV folder files, review records, board file) by the exact-path script, then `git -C SPINE push origin main`; Mission Control republished from `scripts/build-board.mjs` when the session has the Artifact tool.

**Files.** EV `phase12/*`; rollout record; board file; app repo bookkeeping commit; `APP/scripts/security/p12-secrets-cleanup.sh`, `p12-bookkeeping.sh`.
**ACs served.** C B.7 schedule; AC-7, AC-10, AC-11, AC-12 production halves.
**Exit evidence.** The production ledger equals PH: exactly one new row bound to RAW and STORED, plus the recovery row bound to RAW_REC and STORED_REC only if FC-3 ran; T+5, T+30 and T+60 complete by their deadlines and passed (or the 7.9 class and its outcome recorded); branch list empty; secrets folders removed; cost recorded under $2; BOOKKEEPING_SHA recorded with every production-applied artifact reconciled; app branch pushed only after fresh deploy-hook evidence; spine committed and pushed.
**Owner, model.** Claude; Fable medium (execution and observation, `model: "fable"`), Sonnet low (cleanup and records, `model: "sonnet"`).
**Gate.** B (executes only what the release decision approved).
**Blocked by.** Phase 11 approval.

---

## 2. Cross-phase conventions

- **Read-only on PROD until phase 12 step 2.** Every PROD call before that is `execute_sql` with a single SELECT or a call in form F-RO, `list_migrations`, `get_advisors`, `query_logs`, `get_project`, `get_organization`, `list_branches`, `get_cost`, Management API GETs, dashboard reads, or Vercel reads. No PROD write probe, no signup, no form submission (C B.7 "Production write probes ... are excluded"). Multi-statement PROD calls happen only after the branch probes selected F-RO.
- **Timestamps.** Every saved result carries the database `now()` and the local UTC time of the call (`date -u +%FT%TZ`); see R9.
- **Advisors.** `get_advisors({"project_id":"<P>","type":"security"})` on BR before and after the candidate and on PROD at preflight and T+30; supplemental only (C B.8 "Advisor counts are supplemental evidence").
- **Preservation rules (C B.4).** No operational privilege is broadened to make a test pass; the July migrations are never replayed on PROD; the frozen Desktop archive is read-only; SELECT policies, the active-workspace UI filter, platform-admin rows and matchers, and bootstrap/invitation trigger ownership stay as they are; F2 and F4 to F7 and the invitation and platform identity risks are carried as unresolved in the rollout record (shipping F1 does not certify pilot readiness).
- **Lanes (C B.10).** Evidence collection, fixtures, branch configuration and tests inside this plan are A; candidate, security passes, release and any recovery or rollback are B with Codex; the branch spend is C and already authorized by Frank (0.2); any restore from backup is C; no real production row correction or deletion is in scope.
- **Stop rule.** A gate that cannot pass stops only the dependent work; everything independent continues (global item 8, C B.9 last paragraph). A blocked dependent stage is never converted into a passing result with a footnote.

---

## 3. Risk register

| # | Risk | Effect | Mitigation and owner |
|---|---|---|---|
| R1 | Branch creation without GitHub integration: whether `create_branch` works for a project with no GitHub link is **unknown**. | No isolated Auth/PostgREST environment. | Docs check in 3a; if it fails, no fallback is provisioned (C B.6: a second project is not automatically authorized); Claude writes a priced alternate-environment proposal (project, price, parity method) for Codex and then Frank. Local PG17 work continues. Claude. |
| R2 | Branch bootstrap replays the production ledger (tool description), including the real platform-admin seed rows. | Seed values present on the branch until removed. | 3d removes the two seed rows (count-checked, values never selected) before any key relay or client exposure; after every reset the removal repeats before V-HYG. Claude. |
| R3 | PostgREST version behavior on upserts and PUT differs by version. | AC-2 expectations (T2.14 to T2.17, T2.20) may not match. | T2.18 records the version; expectations "record the actual behavior" where the contract says so; any allowed forbidden write is a failure regardless of version. Claude, Codex. |
| R4 | Provider-assigned version (RQ-2). | Repository filename cannot be fixed before production. | Rule observed in S2 before freeze; binding by name, RAW, TRANSFORM_SHA, STORED, sent bytes and receipt; filename-only bookkeeping commit after production (BOOKKEEPING_SHA). Claude. |
| R5 | `apply_migration` transaction semantics and ledger bookkeeping. | A failed assertion could leave partial DDL or a ledger row; a successful payload could commit without its ledger row. | Three atomicity probes in S2 requiring both DDL rollback and no ledger row; the 6d `xmin` observation of the ledger row against the policy and ACL rows; the 6c "DDL applied, ledger missing" class (never re-applied; manual bookkeeping); explicit `begin`/`commit` variant rehearsed if needed. Claude. |
| R6 | Connector result-set, transaction and cleanup behavior for multi-statement strings. | Fingerprint and helper transactions may not return rows, may leak context, or may leave a session idle in an aborted transaction after an error or cancellation. | Probes on BR only; a form is selectable only after branch-proven cleanup after errors and cancellations (three repetitions each, privileged `pg_stat_activity` reads); complete F-RO-T and F-RO-D templates; isolation, read-only, timezone and datestyle validated in every envelope; nonce rule; no missing result counts as a pass. Claude. |
| R7 | Concurrent sessions in the shared spine checkout. | Staging or committing another session's files. | Exact-path scripts, empty-index checks before and after, never `-a`; app work on its own branch and a separate worktree for the build. Claude. |
| R8 | Test identities per standing requests: `test-claude+<RUN>-<id>@example.com`, synthetic data only. | Leftover synthetic users or rows; identity confusion across resets. | RUN fixed before each transformation; V-HYG; created-objects ledger; `cleanup-fixtures.mjs` refuses PROD; branch deletion removes everything; secrets folders removed. Claude. |
| R9 | Clock skew in provenance evidence. | Mis-ordered evidence; version-window false failure. | Database and local UTC per call; version window uses database `now()` around the call; no authorization inference from timestamp proximity (C AC-12). Claude. |
| R10 | 27-versus-26 table count discrepancy (`followup` §1). | Incomplete AC-10 baseline. | Phase 4 step 3 resolves from `pg_class` and `information_schema`; target list fixed before any baseline. Claude. |
| R11 | Auth rate limits on BR during seeding, AC-6 and AC-13. | 429s distort results. | Pacing and retries; parallel tests use pre-created principals except where the contract needs parallel sign-ups (T6.4). Claude. |
| R12 | Default mailer refuses `example.com` when confirmation is on. | AC-6 confirmation-on facts unobservable. | 5b-ii: observe and record the refusal, then the branch-only Send Email sink hook, then the admin-generated fallback with Codex's ruling; otherwise AC-6 blocks (not a passing gap). Claude, Codex. |
| R13 | Budget overrun from unexpected billable categories or billing delay. | Spend over $2. | 3a readiness gate with a worst-case bound; usage reads at T0+24 h, T0+48 h and deletion; delete at the first $1.50 reading or T0 + 60 h. Claude. |
| R14 | The worker forbids external-service writes; it may also fail to run WebKit unattended or to reach localhost or the branch. | Blind acceptance incomplete. | CDCE: Codex authors and evaluates, Claude executes verbatim and returns raw evidence; read-only probes P-NET, P-CRED and P-WEBKIT before dispatch; separate read-only audit exchange for hidden state; missing mutation or browser coverage holds the release; missing WebKit holds the release (RQ-5). Claude, Codex. |
| R15 | `auth.uid()` reads legacy settings (`request.jwt.claim.sub`) that override `request.jwt.claims`. | AC-7 evaluates the wrong identity. | Definition read in 6e; legacy keys cleared per call; `uid_matches` must be true. Claude. |
| R16 | Column ACL canonical form after revoke (`{}` versus NULL). | AC-14 step 3 false inequality. | `raw_acl_null` recorded; reported to Codex with `aclexplode` equivalence. Claude. |
| R17 | Event triggers fire on DDL. | AC-11 failure. | Bodies and called routines captured and dispositioned before freeze (6f); complete fingerprints P0 versus P1 authoritative; counters supplemental. Claude. |
| R18 | Uploaded-file inequality of the serving deployment (Q18). | Unknown membership-writing code in production. | 6f compares membership-writing files; unexplained difference blocks candidate approval. Claude. |
| R19 | A sign-in by a real user between production captures changes `auth.users` volatile columns. | AC-10 difference to explain. | 7.2 rule: exact changed columns plus correlated Auth log activity; unexplained fails; `stable` diagnostic only. Claude. |
| R20 | `reset_branch` does not restore the 19-version baseline (replays from an unexpected source, or leaves rows). | Dependent stages cannot run on a valid baseline. | Rehearsed in S2 before any fixture; V-RESET after every reset; failure blocks dependents; only a new Lane B decision (and, for a second environment, Frank's priced approval) continues. Claude, Codex. |
| R21 | Clean-bootstrap teardown is incomplete or removes provider state. | 10B compares against the wrong starting point. | Teardown generated from E-PARITY and reviewed by Codex in phase 9; empty-state check including provider ACLs, default ACLs, extensions, event triggers and role settings; failure blocks release acceptance. Claude, Codex. |
| R22 | Stale deploy-hook facts make a feature-branch push deploy. | Unreviewed deployment. | Deploy-hook evidence refreshed within 60 minutes before each push (0.4); any trigger found holds the push for Lane B. Claude. |
| R23 | Vitest's sequencer reorders files, and `singleFork` was removed in Vitest 4. | Shared-fixture suites run out of order; false results. | One awaited vitest invocation per file in manifest order; observed order asserted from the JSON timestamps (PR2-20). Claude. |
| R24 | A timed-out `apply_migration` is still running when reconciliation reads the state. | A retry overlaps the original; duplicate bookkeeping. | Marker in every statement; `pg_stat_activity` poll until terminal; hold without retry while running or ambiguous; Lane B (PR2-24). Claude, Codex. |
| R25 | Credential-form journeys are covered neither by the standing requests nor by the registry exception while an API path exists. | Browser coverage of sign-up through the application missing; the release holds. | Held pending a recorded Lane B decision (phase 10 step 8); no exception created by this plan; API-first sessions for every other journey. Codex (Lane B). |
| R26 | A worker result is absent, truncated or unbound, or ran on another model or effort. | A failed or partial review read as a verdict. | DISPATCH: child status from the worker's recorded status line, model and effort from the run header, the `BOUND:` line and the terminal nonce required; no fallback without `-m` (PR2-26, ruling (c)). Claude. |
| R27 | F-RO-D's first-statement `SET TRANSACTION` is rejected inside a DO body because a snapshot already exists. | F-RO-D unavailable. | Probe 5 decides on BR; F-RO-D is selectable only with `iso = repeatable read` reported; if neither form qualifies, PROD multi-statement captures and activation block. Claude, Codex. |

---

## 4. Timeline

Ordered. "$0" work needs no branch; "branch" work runs under Frank's recorded authorization after the 3a gate.

| Order | Work | Cost state |
|---|---|---|
| 1 | Codex plan review round 3 of this file (the last round; an unresolved disagreement goes to Frank with both positions); dispositions | $0 |
| 2 | Phase 1 identity and EV folder | $0 |
| 3 | Phase 2 live-ledger read, then the Q7 rename script and commit on the working branch | $0 |
| 4 | Phase 3a readiness gate: price refresh, all-in categories, docs and tool-semantics facts, Auth route probe; Q1 production Auth configuration read (read-only) | $0 |
| 5 | Phase 3b: authorization recorded (no request) | $0 |
| 6 | Phase 4 PROD halves (single SELECTs): production ledger, catalog fingerprint, event-trigger bodies, 27-versus-26 reconciliation | $0 |
| 7 | Phase 6 drafting: candidate with INV, probe files, static scan, local PostgreSQL 17 rehearsal with INV falsification and CANON tests, PROD half of the path inventory, Q18 file comparison | $0 |
| 8 | Phase 7 drafting and single-SELECT PROD reads: catalog and placeholder captures, inverse and recovery SQL, failure-to-action table, backup evidence (Q19); the CANON exception binding waits for F-RO (order 14) | $0 |
| 9 | Phase 5 and 8 code: fixture scripts, manifest template, vitest security config and suites, SQL files, stage scripts | $0 |
| 10 | Claude's security pass on the SQL alone (preliminary; final pass after freeze) | $0 |
| 11 | S0: branch creation, RUN1, inventory, seed removal, integrations | branch |
| 12 | S1: phase 4 branch halves (E-PARITY) | branch |
| 13 | S2: connector probes with the error and cancellation cleanup proofs, F-RO selection; marker-visibility and psql-route probes; forward atomicity probe; baseline INV falsification; draft-candidate rehearsal with the ledger-and-DDL observation; recovery and inverse probes; reset and V-RESET (LIFE-2) | branch |
| 14 | Production multi-statement baselines in form F-RO (CANON exception binding, fingerprints, helper evaluation, detector baseline) | $0 (after 13) |
| 15 | S3 freeze and candidate commit | branch |
| 16 | S4 to S6: allowlist, key relay, seeding, baseline behavior, fixture restore, detector falsification | branch |
| 17 | S7 to S9: pre-apply captures, apply, post captures, candidate suites, AC-13, AC-6 variants, AC-14 rehearsal | branch |
| 18 | S10: reset, V-RESET (LIFE-3), RUN2 world, single candidate apply; then T23 | branch |
| 19 | Phase 9 final passes (Claude and Codex), including review of the 10B teardown | branch |
| 20 | Phase 10 probes; CDCE blind runs 1 and 2 with R-BLIND between; supplementary device runs | branch |
| 21 | Phase 10B clean bootstrap (last branch use) | branch |
| 22 | Phase 11 rollout record and Codex release decision | branch (evidence complete) |
| 23 | Phase 12 production execution and observation | $0 incremental |
| 24 | Branch deletion (no later than T0 + 60 h), cost record, secrets removal, bookkeeping commit, deploy-hook refresh and push, records and spine push | $0 |

If the release decision is not reached by T0 + 60 h, branch evidence is saved and the branch deleted; a renewed branch needs a new priced authorization from Frank.

---

## 5. Open questions carried and review rulings applied

| Question | Status | Resolved in |
|---|---|---|
| Q1 Auth configuration (production and branch) | Unknown. Route: Management API GET through the CLI login (5b), else dashboard read in Frank's Chrome, recording non-secret values (C B.9; standing requests). | Phase 3a (production read, $0) and phase 5b (branch); values enter rollout record item 4 |
| Q6 Vercel ownership and Git link (F13) | Carried as an app-release blocker; not a blocker for this database-only release (C B.9; coverage-gap table). Deployment configuration is preserved, and stale linkage facts never authorize a push (0.4 refresh). | Phase 11 records it; phase 12 confirms the serving deployment is unchanged |
| Q18 Uploaded-file equality of `dpl_81KsodupbGvm9fJjtiM29W11Pipn` | Unknown. | Phase 6f for membership-writing files (blocks candidate on unexplained difference); a full-tree claim is not made |
| Q19 Backup coverage | Unknown. Blocks production activation (C B.9). | Phase 7.10 with a usable recovery point, re-read in preflight |

Rulings from plan review round 1, as applied:

- **RQ-1** (phase 6a notes, 6f): TRUNCATE, REFERENCES, TRIGGER and MAINTAIN stay for release 2, conditional on the path inventory finding no application-reachable route that exercises them; they are not described as harmless; the candidate comment says anon loses INSERT, UPDATE and DELETE and keeps SELECT, with the four other privileges unchanged; a reachable bypass requires a bounded scope amendment.
- **RQ-2** (6c): provider-assigned version binding accepted, with the assignment rule observed before freeze and the binding of payload, rule, target, historical ledger, submitted bytes and stored representation, then the filename-only reconciliation.
- **RQ-3** (5a): outsider and platform principals own bootstrap workspaces; those memberships are recorded and target non-membership is asserted per test.
- **RQ-4** (7.4): the bootstrap-shape rule is a null-safe consistency check for the reviewed baseline only.
- **RQ-5** (phase 10 steps 12 and 13): Claude Chrome and Simulator runs are supplementary; WebKit is required coverage, now provided by the CDCE executed journeys and by Codex's own read-only WebKit journeys in the unattended lane (ruling (a) moved every write and signed-in journey out of the worker); missing WebKit holds the release with no waiver.

Rulings from plan review round 2, as applied:

- **(a)** (phase 10, 0.9, R14): worker writes to the branch are rejected; P-WRITE-AUTH is removed; writes and signed-in browser journeys run through CDCE (Codex authors and evaluates, Claude executes verbatim, raw evidence returned); privileged hidden-state reads stay a separate read-only exchange; the credential-form journeys are held pending a recorded Lane B decision.
- **(b)** (6a notes, S3): the `auth.uid()` placeholders, and the helper ACL placeholders of I8 under the same gate, stay until the mandatory pre-freeze gate: one exact read-only PROD capture, review of claim resolution, comparison with BR, inclusion in the rehearsed and hashed candidate; `render-sql.mjs` refuses any artifact with a remaining placeholder.
- **(c)** (0.3, 0.9): `-m gpt-6-astra` is always passed; the effective model and effort `high` are verified from the run's own header by DISPATCH; a failed model stops the dispatch or is replaced only by another explicitly named supported model with a recorded reason; no fallback by omission.
- **(d)** (0.8 V-RESET, S2 step 8): reset semantics are observed at S2 before any fixture exists; any observation other than R-REPLAY blocks every dependent stage; no second environment.

Coverage-gap table dispositions: clean bootstrap with real Auth is executed (10B), not a gap; AC-6 confirmation-on is established by 5b-ii or AC-6 blocks; Q6 stays carried as an app-release blocker; WebKit is an execution blocker to attempt (phase 10 step 12), not a waiver; the credential-form journeys are held pending a recorded Lane B decision (phase 10 step 8) and hold the release while held.
