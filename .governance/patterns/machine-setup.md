# Pattern: Working From Any Machine or Platform

> Canonical reference for portability. Replaces `MACBOOK-HANDOFF.md` (removed 2026-10-31).
> Update here, not in the blueprint.

**Version:** 1.2.0 (2026-10-31)

## The idea

One source of truth (the spine, `thefranklujan/craftedandco-hq`), distributed three ways and
never edited anywhere but the spine:

| Where you work | How the rules arrive | Memory |
|----------------|----------------------|--------|
| Claude Code or Codex on a Mac, in the spine | `AGENTS.md` / `CLAUDE.md` in the folder; global pointers in `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md` | `~/.claude/projects/<spine key>/memory`, a clone of `thefranklujan/claude-memory-craftedandco` |
| Claude Code or Codex on a Mac, in an app repo | the app's `AGENTS.md` loader plus its pinned `.governance/` copy and `.claude/skills/crafted-*` | same memory only if the session is opened from the spine path; app-path sessions have their own (usually empty) memory |
| Claude Code cloud session on an app repo | the same `AGENTS.md` loader and `.governance/` copy, committed in the repo | none. Everything the session needs is in the repo |
| Any folder without a synced copy | the `crafted-spine` plugin: its `crafted-blueprint` skill opens the packaged blueprint, the other skills open the pattern docs. Best effort: a skill must be invoked, so this is weaker than a loader in the repo | as above |

## New machine, five commands

```bash
brew install gh git node
gh auth login
gh repo clone thefranklujan/craftedandco-hq "$HOME/Crafted & Company/Code/CraftedAndCo"
"$HOME/Crafted & Company/Code/CraftedAndCo/scripts/setup-machine.sh"
codex login
```

The script is idempotent and non-destructive: it installs the Claude Code and Codex CLIs if
missing (asks first), sets the global git identity to `franklujan@gmail.com` when none is set
(Vercel blocks deploys of commits from any other author), brings the spine current, writes the two global pointer files (backing
up anything different), registers the Codex plugin and the spine plugin, clones the memory
repo into the path Claude keys on, merges any local memory into it, commits, and pushes, then
clones or fast-forwards the Knowledge vault (below).
Flags: `--yes`, `--no-push`, `--skip-plugins`, `--memory-hooks` (adds a pull-on-start,
push-on-stop pair to `~/.claude/settings.json`; off by default). Both the script and the
hooks sync memory through `scripts/memory-sync.sh`, which never commits or pushes after a
failed or conflicted pull; `scripts/memory-sync.sh status` shows whether it is blocked.

Keep the same username and path on every machine. The folder layout around the Spine (Brands, Code,
Knowledge, Archive) is decided in `Master Plan/COMPUTER-ORGANIZATION-AUDIT-AND-PLAN-2026-10-03.md`:
app repos are one clone each in `~/Crafted & Company/Code/<repo>`, beside the Spine. Claude's memory directory is keyed on the
absolute project path, so a different path means empty memory. Keep iCloud Desktop sync off
for code; the Desktop checkout on the Mac Studio is a frozen archive.

## Keeping app repos current

```bash
scripts/sync-all.sh --check    # which apps are current, which drifted
scripts/sync-all.sh            # refresh every app and commit locally; never pushes
scripts/sync-governance.sh "<app dir>" --init "<Name>"   # bring one new app onto the Spine
```

Run `sync-all` after any Spine change that touches `AGENTS.md`, `docs/patterns`, or the
`crafted-*` skills. It commits only the generated files in each app and never pushes; it ends
with the list of apps whose governance commit still needs publishing. Publishing is a push to
that app's branch, done per app under Blueprint Part 3: always a Lane B release with a rollout
record. `allow_push` in `.frankos.json` only says whether a script may push; `false` means the
release is pushed by hand, still under Lane B.

## Obsidian: the durable private knowledge home

Frank's vault is `~/Crafted & Company/Knowledge/Frank Lujan Obsidian Vault/` (the folder Obsidian opens, inside the
Knowledge checkout decided 2026-10-03; outside iCloud). `scripts/export-to-obsidian.sh` mirrors into `Spine/` inside it:
Claude's memory files, `work/reviews`, `Master Plan`, the Blueprint and pattern docs. It runs after
every successful `memory-sync.sh push`, writes one way, never deletes, and skips any note Frank has
edited in Obsidian (tracked by hash in `Spine/.spine-export.json`). Only the machine that has the vault exports (a missing vault folder means skip, never create): the
first to run it writes its name to `Spine/.exporter-host` and the others skip, because hashing
iCloud placeholders on a second machine forces downloads and stalls. To move the job to another
machine run the export there once with `CRAFTED_OBSIDIAN_TAKEOVER=1`. Frank's own notes live anywhere
outside `Spine/`. Agents do not write to the vault directly; they write memory, and the export
carries it over.

**Knowledge vault.** `~/Crafted & Company/Knowledge` is a clone of the private repo
`thefranklujan/claude-knowledge-vault` (created 2026-10-31 from the MacBook Pro, which holds the only
Obsidian install and the `Spine/.exporter-host` claim). `setup-machine.sh` clones it when the folder
is missing and otherwise fast-forwards it from `origin/main` only when the checkout is clean; it never
forces, never resets, and leaves a folder that is not that checkout untouched with a warning. Per-device
Obsidian state (`.obsidian/workspace*.json`) and the FrankOS capture-status beacon are ignored. After every
successful export the script commits everything in the checkout, Frank's own notes included, and pushes
fast-forward only; a rejected push is reported for a by-hand pull, never forced. So another machine sees
Frank's notes and the Spine exports as of the last memory push from the exporting machine.

## Not carried, on purpose

`.env` files (`vercel env pull .env.local` per app), `node_modules` (`npm ci`), MCP connector
OAuth (`/mcp` in Claude Code), the Chrome extension, Xcode signing, and
`~/.claude/settings.local.json` permission allowlists. The old `thefranklujan/claude-config`
repo (global instructions from the Mac mini era, scheduled-task skills) is superseded for
instructions; its scheduled-task skills are not installed by this script.

## Rule changes reach open sessions on their own

`~/.claude/hooks/rules-changed.sh` runs as a `UserPromptSubmit` hook in the user settings. On every
prompt in every session it hashes `~/.claude/CLAUDE.md`, the spine `AGENTS.md` and the registry,
compares against a per-session marker under `~/.claude/.rules-seen/`, and when they differ injects a
"RULES CHECK" line telling the session to re-read both files (plus a warning when the session sits
in the frozen Desktop checkout). Nobody messages open threads after a governance change; the next
prompt in each thread carries the notice. The hook and its marker directory live in `~/.claude`,
which the SessionStart/Stop hooks keep synced across machines. Registration (user settings,
`hooks.UserPromptSubmit`):

```json
{ "hooks": [ { "type": "command", "command": "~/.claude/hooks/rules-changed.sh", "timeout": 10 } ] }
```
