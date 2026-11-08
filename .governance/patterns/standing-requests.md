# Pattern: Standing requests

> Canonical reference. Blueprint Part 3 rule "Standing requests" (6.9.0, 2026-11-07, Frank's
> direction: review the requests that kept reaching him, signing in and testing forms among them,
> anticipate the rest, and settle which ones Claude Code or Codex handle without weakening
> security). This page is the list. A request on it is handled the way its row says, with no
> question to Frank; a request not on it is read through the lanes as before. The registry
> (`tool-capability-registry.md`) governs the tools; `acceptance-testing.md` holds the test
> mechanics (identities, cleanup, preview readiness); this page says who does what and where the
> line is.

**Version:** 1.0.0 (2026-11-07)

## The four boundaries

Every row below follows from these four. When a row and a boundary seem to disagree, the boundary
wins, and the row is a defect to fix here.

1. **Identity.** Agents never act as Frank. His passwords, 2FA codes, OAuth consents, CAPTCHAs,
   payment methods and identity-bearing accounts are his alone (Lane C item 4). Agents act in two
   other identities: as themselves inside a provider session Frank has opened (the secrets relay),
   and as the app's own test identities, accounts the agents create through the app's tested
   sign-up or seed path with credentials they generate. A production check that needs Frank's own
   account uses the session he already holds in his Chrome, read-only, submitting nothing, and the
   agent never sees, copies, exports or stores his credential or his cookies.
2. **Data.** Test traffic is marked and reversible: a reserved test identity, a run id in the
   free-text field, every created row recorded by id and removed by id afterward through the
   app's own API or an approved cleanup, and never a copy of production data as a fixture. Real
   customer or student rows are never edited by hand (Lane C item 5).
3. **Secrets.** Every credential an agent creates moves by blind relay and lives only where it is
   used: the provider's env store, or `~/.secrets/<app>/` at mode 600. It never appears in a tool
   argument, a transcript, memory, a repo, a doc, a chat or a browser form typed by hand. A preview
   credential is never reused for production. Rotating or replacing a non-identity application or
   infrastructure secret (an API key, a database password, an app's own admin credential held as an
   environment secret) follows the registry row "Secrets relay". Nothing on this page grants
   authority to reset, replace, enter or deliver a credential for an account that carries Frank's
   identity (Lane C item 4).
4. **Outside.** Nothing reaches a person who is not Frank or one of the two agents: no email,
   text, post, invite, review request or form submission to a real address, no public page, no
   store submission (Lane C item 3). Test email goes only to a mailbox Frank owns that an agent can
   read through a connector, or to a reserved address that never delivers.

## Look before you list

Before a line is written under **Needs from Frank**, the agent checks whether the thing is already
reachable: a tab in Frank's Chrome through the extension; the built-in browser pane (it has carried
Google sign-ins); a signed-in CLI (`vercel whoami`, `gh auth status`, `clerk whoami`,
`supabase projects list`, `op whoami`); a connected connector (Vercel, Supabase, Gmail, Airtable,
Notion, Pipedrive, Clerk); or an identity the agents own (a preview test account). What is
reachable is agent work. What is not goes on the list as one line naming the sign-in and the URL,
and the agent keeps going with everything that does not depend on it. A **Needs from Frank** line
that a probe would have cleared is a defect, exactly like a test handed to Frank.

## The list

| Request | Who | How | What stays Frank's |
|---------|-----|-----|--------------------|
| Sign in to the app under test as admin or member (preview, local, staging) | Agents | The app's own test identity: an account created through its tested sign-up or seed path, or the preview admin credential the agents generated and placed as a preview-only env var. The session is established through a CLI or API path where one exists (a seeded session, the auth provider's test token, the app's own admin API); otherwise the synthetic credential is entered under the browser-entry exception in the registry row "App test identities and preview credentials" (synthetic credential only, destination verified, credential-bearing captures off, never a value in a tool call; mechanics in `acceptance-testing.md`, "Signed-in checks") | Nothing |
| Sign in to the app on production | Agents, from Frank's own session | Frank signs in once in his Chrome when the brief lists it; the extension drives that tab read-only: pages, console, network, screenshots, GET requests. No form is submitted, no setting changed, no cookie exported. Member-tier apps may instead name a production test account in the brief | The one sign-in click and any 2FA |
| Test a public form on a preview (contact, apply, lead, request) | Agents; the non-author runs the blind test | Reserved test identity and run id, submissions that exercise validation, honeypot, bounds and success, rows recorded and removed by id, downstream sinks on test tiers or off (`acceptance-testing.md`, "Form submissions") | Nothing |
| Test a form on production (the "real lead test") | Agents | One submission with the reserved identity and run id; the alert is read in Frank's mailbox through the Gmail connector; the stored row is removed by id through the admin path or left marked as test when the brief says so; a CRM lead it created is deleted; the record names each sink and what was done | Nothing, unless the form writes to a third party that cannot be cleaned up, which the brief then names |
| Verify an outbound email arrived (lead alert, magic link, receipt, digest) | Agents | Read-only search of the receiving mailbox through its Gmail connector by run id or subject; nothing replied, forwarded, labelled or trashed; no personal mail quoted into a record | Nothing |
| Sign up a test account that needs email verification or a magic link | Agents | Preferred: the auth provider's admin API generates the link or code server-side against the preview project and a script consumes it, so the bearer value never enters tool output. Fallback: a plus-address on a mailbox a connector reads, proven to resolve to a distinct test account; the message is correlated to the exact recipient, the created account id, the environment and the request time, its issuer and destination origin are checked against the preview independently of the message text, and the link is followed by page script inside the test browser context without the token being returned or passed as an argument. A link or code is a bearer credential: it moves only by blind relay, never through connector output or a tool argument | Nothing |
| Preview will not boot, or a feature answers "not configured" on the preview | Agents | Preview parity check (`acceptance-testing.md`, "Preview readiness"): names-only env listing, missing values placed preview-only by blind relay from a test-tier source (development instance keys, staging database, test-mode payment keys), redeploy, smoke | A provider sign-in only when no CLI, connector or open tab already holds one |
| Reach an SSO-protected preview | Agents | The project's Protection Bypass for Automation secret from `~/.secrets/vercel/bypass/<project>`, passed to the test run as an environment variable and sent only to the preview origin: browser tests run the published `bootstrapBypass()` helper (one Node request there with `x-vercel-set-bypass-cookie`, outside Playwright, no redirect followed, debug output off), then browse on the host-only `_vercel_jwt` cookie; scripted checks put the header only on preview-origin URLs and follow no redirect. Never `setExtraHTTPHeaders`, `extraHTTPHeaders`, a `route.continue` header handler or the query form; never printed or written into a brief, record, trace or HAR; rotated the same day if it reaches any other origin (Frank's yes, 2026-11-07; procedure in `acceptance-testing.md`, "Preview readiness" item 5). A share link minted per run through the Vercel connector only for a project with no secret, redacted in every saved artifact | Nothing |
| Create test users, orgs, roles or seed data in a development or preview tier | Agents | The provider's CLI or API in a development instance, or the app's own seed path; synthetic data only; recorded by id | Nothing |
| A non-secret console step inside a provider session Frank has opened (a DNS verification or mail-authentication record, a sitemap resubmission, a preview redeploy, an environment scope change on a preview, a project setting on a project the brief names) | Agents | Done in that session under the existing lanes: Lane A for a step the brief names; a webhook endpoint, an OAuth app registration, or any change to an auth, cron or webhook entry point is a Lane B security change with its own review; a production redeploy, promotion or env change is a release with its rollout record. Console access is capability, never approval (registry row "Console actions inside a session Frank has opened"); the record says what changed and where | Sign-in, 2FA, consent screens, payment methods; buying or transferring a domain; deleting a project or account; plan or billing changes |
| Cross-browser and device checks | Agents | The matrix in `acceptance-testing.md`: Chrome through the extension, iPhone Safari through the simulator, WebKit through Playwright; a check no agent can run is a recorded gap | Nothing |
| Read logs, analytics, usage, advisors, deployment status | Agents | Read-only connector and CLI calls; no raw log with personal data pasted into a record | Nothing |
| The session's permission check refuses a step governance allows | Agents report, Frank clears once | The agent stops that operation, reports the exact command, the refusal and the row or rule that allows it, and asks once for the allow rule, for Frank to run that one command, or for his direction in chat; it does not change tool, transport or invocation to obtain the same effect (`Known refusals` below) | The allow-list edit, the one command, or the direction |
| Delete a project, repo, account, branch with unmerged work, or real data | Frank | Lane C item 2 | All of it |
| Spend, buy, change a plan or price | Frank | Lane C item 1, unless the brief Frank said go to named the item and its price | All of it |
| Send to, post for, or publish to anyone outside the two agents | Frank | Lane C item 3; agents draft, Frank sends | Sending and publishing |
| Content only Frank has (his photos, his wording, his numbers, a decision between options) | Frank | Agents ask once, in one consolidated line, and keep building around the gap | The content |
| A Lane B disagreement still open after three rounds | Frank | Lane C item 8; both positions, in his words | The call |

## What a brief lists at its top

The brief names, in one short block before anything else, the things only Frank does for that
piece of work: which sign-ins (provider and URL), whether a production sign-in in his Chrome is
needed for the acceptance, any consent or payment-method step, and any Lane C step the brief is
asking his go for (spend with its price, a live-data step in a runbook, an account it will create).
Everything else in the brief is agent work by this list, and Frank is told afterward in the
closing report. A brief that lists a test, a form submission, a preview fix or a console step as
Frank's is a defect.

## Known refusals of the session's permission check

The desktop app's permission classifier sometimes refuses a step that governance allows. A
permission denial is not an execution failure: the agent stops that operation, reports the exact
attempted command, the refusal and the row that allows it, once, and continues with everything
else. It does not change tool, transport or invocation to obtain the same effect; it resumes only
after the permission is explicitly granted (a standing allow rule in `~/.claude/settings.json` that
Frank adds, Frank running that one command, or Frank's direction in chat, quoted in the record).
A CLI or API fallback is for an ordinary execution failure (a tool bug, a prompt that cannot be
answered non-interactively) where no permission denial occurred, and it keeps the original target,
environment and branch scope. A refusal is never a reason to hand Frank the whole task.

| Step | State on this Mac | Standing fix |
|------|-------------------|--------------|
| `pbpaste \| vercel env add NAME <env>` (blind relay) | Allowed since 2026-11-01 (`Bash(vercel env add:*)`) | In place |
| `git push` to a branch | Allowed since 2026-11-01 (`Bash(git push:*)`) | In place; a push to a deploying branch is still a Lane B release |
| `codex`, `codex-worker` | Allowed | In place |
| `gh repo create` | Refused | Frank runs the one command the agent prints |
| Edits to `~/.claude/settings.json` or the rules hook | Refused | Frank edits; the agent prints the exact rule |
| Listing secret values (`vercel env pull`, `op item list`, key pages read in full) | Refused as credential exploration | Not fixed, by design: use names-only listings (`vercel env ls`), prefix-and-length checks, and the blind relay |
| Supabase connector `apply_migration`, `execute_sql` | Per-tool approval in the app; Frank allowed them 2026-11-01 | Ask once per session when prompted; the SQL is shown first either way |
| A branch-scoped preview secret through the clipboard relay | Denied 2026-11-07 15:15 CST (secret-store write); cleared by Frank's direction in chat at 16:34 ("you do it"), after which the stdin form ran under the existing allow rule | Frank's direction or the allow rule; the denial itself is not cleared by changing the invocation |

When a new refusal appears, add its row here with the denial and how it was cleared (an allow
rule, Frank running the command, or his direction in chat), so the next session does not
rediscover it. A row without a clearance stays marked denied.
