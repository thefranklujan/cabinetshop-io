# Pattern: Acceptance testing is agent work

> Canonical reference. Blueprint Part 3 rule "Agents test; Frank is never the test
> runner" (standing order, 2026-11-01). This page says how. A session that cannot run a
> check records a gap in the rollout record with the method tried; it never hands the
> check to Frank.

## Who tests

Whoever built the change does not test it alone. The other agent runs the acceptance:
Codex tests Claude's work blind (acceptance criteria, fixtures, deployment id; none of the
builder's notes); Claude tests every Codex chunk. Frank may look at the app when he
chooses; his look is extra evidence, never a gate and never a request.

## Blind brief standard

A blind brief for a preview behind an auth provider's sign-in carries these three rules. Each
one exists because its absence produced a false reading in November 2026 (Command PRO v2,
`work/reviews/2026-11-01-release-command-pro-v2-governance-6-7-1-r2.md`, where a probe that
aborted one of Clerk's requests rendered a blank sign-in and read as a product failure).

1. **No interception.** The run blocks, routes and modifies no request. The auth provider's
   frontend API (for Clerk, `*.clerk.accounts.dev`, GET and POST, including `POST /v1/environment`
   and the dev-browser handshake), push and Vercel requests all proceed; they are part of the page
   loading. The brief's prohibitions are on the run's own actions instead: no typing, no submit,
   no Enter, no clicks, no navigation off the preview host beyond the page's own redirects, which
   are recorded.
2. **Readiness asserted.** After loading the sign-in page the run polls up to 20 seconds for the
   visible identifier input (Clerk: `input[name="identifier"]`) and the heading, and records whether
   and after how many milliseconds they appeared. If they never do, it records the visible text (or
   that there is none), the HTML length and a screenshot. A 200 status is not readiness.
3. **Two independent runs.** The whole sequence runs twice, each in a freshly launched browser, at
   phone (375×812) and desktop (1280×800) widths. The record reads the two together; a difference
   between them is a finding, not noise.

The brief also hands over preview access by the bypass procedure (Preview readiness, item 5),
asks for exact observed values (statuses, headings, timings, every console and page error with its
page), forbids speculation and makes no release decision. A worked brief:
`work/reviews/assets/2026-11-08-release-command-pro-v2-deps-r1/blind-brief.md`.

## Browser and device matrix, and the tool for each

| Target | Tool on this Mac | Notes |
|--------|------------------|-------|
| Desktop Chrome | Frank's own Chrome through the Claude in Chrome extension (`mcp__claude-in-chrome__*`), the default (global item 10); the built-in browser pane only when the extension is not connected | Console via `read_console_messages`; network via `read_network_requests`; `resize_window` for widths |
| iPhone Safari | iOS Simulator (`mcp__Claude_Code_iOS_Simulator__control`): `open_url` to the preview, `screenshot`, `tap`, `text`, `rotate` | Real Mobile Safari rendering, native `<select>` pickers, keyboard, safe areas. iPhone 17 Pro simulator recipe in `project_homebook_build_2026_10_24` memory |
| Desktop Safari (WebKit) | Playwright WebKit in the Codex worker lane (headless, proven unattended 2026-10-31) or `safaridriver` for the real Safari | `safaridriver --enable` is a one-time admin step; list it at the top of the brief if the real Safari is required |
| Firefox | Playwright Firefox | Only when the brief names it |

Vercel preview protection: open the `_vercel_share=` link once per browser context so the
cookie is set, then every page on that preview works. In the simulator, `open_url` with the
share link does the same.

## Native form checks (the three that used to go to Frank)

1. **Select menu readable on a dark page.** Open the `<select>` with a tap or click and
   screenshot it. In the simulator the native picker renders exactly as on a phone.
   Desktop: screenshot the open list; also read `getComputedStyle(select).colorScheme` and
   the `option` background and color.
2. **Empty submit shows the browser's validation bubble.** Click submit with nothing
   filled; screenshot; read `document.activeElement` and `form.querySelector(':invalid')`
   through page script; confirm the first invalid field is focused and outlined.
3. **Autofill keeps the field readable.** Trigger the `:autofill` / `:-webkit-autofill`
   state in page script (set the value, then read computed background and color under a
   stylesheet rule that targets the pseudo-class) and screenshot; in the simulator, use the
   keyboard's contact autofill when the simulator has a Me card. Record which method ran.

## Preview readiness (before any blind test or signed-in acceptance)

The dispatcher runs this list before handing the run its preview access (item 5); a blind test
against an unready preview wastes a Codex run and, twice in November 2026, read as a product failure
(a 503 "not connected", an admin sign-in that failed closed) when the cause was a Preview
environment with no values.

1. **Environment parity, names only.** `vercel env ls` (never `pull`); compare the Production and
   Preview columns against the names the app's `ENV.md` or `.env.example` lists. A value missing on
   Preview is placed preview-only by blind relay (`pbpaste | vercel env add NAME preview --yes`, or
   the API body from a file) from a test-tier source: the auth provider's Development instance
   keys, the staging or branch database, the payment provider's test keys. A production secret is
   copied to Preview only when the app has no test tier for it and the brief says so.
2. **Test identities exist and sign in.** The preview admin credential, or the member test
   accounts, are in place (`Signed-in checks` below) and one smoke sign-in by the dispatcher passes.
3. **Data separation stated.** The preview's store is not production, or the record names the
   tables preview and production share and confirms production does not read unreleased rows.
4. **Sinks on test tiers or off.** Email, CRM, payments, push and paid API calls point at test or
   development tiers on the preview, or are disabled there; the record says which.
5. **Access.** Each SSO-protected project the agents release carries a Protection Bypass for
   Automation secret (Frank's yes, 2026-11-07), stored at `~/.secrets/vercel/bypass/<project>` at
   mode 600 and never written into a brief, script, record, log or repo. The secret goes to the
   preview origin and to no other origin (fixed 2026-11-07 after Codex found the first version of
   this item sent it everywhere; record
   `work/reviews/2026-11-07-codex-review-bypass-secret-origin-scope.md`).
   - **Handing it to the run.** The dispatcher passes it as an environment variable on the
     `codex-worker run` command line
     (`VERCEL_AUTOMATION_BYPASS_SECRET="$(cat ~/.secrets/vercel/bypass/<project>)" env -u NODE_OPTIONS -u NODE_DEBUG -u DEBUG -u PWDEBUG codex-worker run ...`;
     the worker passes the environment through to Codex, verified 2026-11-07). The brief names the
     preview origin (`https://<deployment>.vercel.app`) and tells Codex to read
     `process.env.VERCEL_AUTOMATION_BYPASS_SECRET` and never print it.
   - **Browser tests bootstrap a cookie once, outside Playwright.** Playwright records its own API
     calls (call log, test steps, reporters, traces) before a caller's `catch` runs, and a failed
     request's record holds its headers (Codex reproduced both the error and the Playwright Test
     reporter path with a dummy value, 2026-11-07). So the one request that carries the secret is
     made with Node's own `http`/`https` client, bounded, following no redirect, its error text
     discarded; only the resulting cookie is handed to the browser context. The test uses this
     helper as written, before any page opens:
     ```js
     async function bootstrapBypass(context, origin) {
       // Node diagnostic reports list every environment variable, the secret included, and can be
       // armed from NODE_OPTIONS or the command line; turn every trigger off for this process first,
       // so no error below, or later in the run, writes one.
       if (process.report) Object.assign(process.report, { excludeEnv: true,
         reportOnUncaughtException: false, reportOnFatalError: false, reportOnSignal: false });
       // Node reads NODE_DEBUG and NODE_OPTIONS at startup (http/https/net/tls debug output prints
       // request headers); Playwright's DEBUG output prints its calls. Refuse, never unset.
       if (process.env.NODE_OPTIONS || process.env.NODE_DEBUG || process.env.DEBUG || process.env.PWDEBUG)
         throw new Error('bypass bootstrap refused: NODE_OPTIONS, NODE_DEBUG, DEBUG or PWDEBUG is set');
       const url = new URL('/', origin);
       const secret = process.env.VERCEL_AUTOMATION_BYPASS_SECRET;
       if (!secret) throw new Error('bypass bootstrap failed: secret missing');
       const lib = url.protocol === 'https:' ? await import('node:https') : await import('node:http');
       const res = await new Promise(resolve => {
         const fail = () => resolve({ status: 'request-failed', setCookie: [] }); // error text never kept
         try {
           const req = lib.request(url, { method: 'GET', timeout: 30000, headers: {
             'x-vercel-protection-bypass': secret, 'x-vercel-set-bypass-cookie': 'true' } },
             r => { r.resume(); resolve({ status: r.statusCode, setCookie: r.headers['set-cookie'] || [] }); });
           req.on('timeout', () => req.destroy());
           req.on('error', fail);
           req.end();
         } catch { fail(); }
       });
       const raw = res.setCookie.find(c => c.startsWith('_vercel_jwt='));
       if (res.status !== 307 || !raw) throw new Error(`bypass bootstrap failed: status=${res.status} cookie=${Boolean(raw)}`);
       const [pair, ...attrs] = raw.split(';').map(x => x.trim());
       const maxAge = Number((attrs.find(x => /^max-age=/i.test(x)) || 'max-age=3600').split('=')[1]) || 3600;
       await context.addCookies([{ name: '_vercel_jwt', value: pair.slice('_vercel_jwt='.length), url: url.origin,
         expires: Math.floor(Date.now() / 1000) + maxAge, httpOnly: true, secure: url.protocol === 'https:', sameSite: 'Lax' }]);
     }
     ```
     Vercel answers 307 to the same path with `_vercel_jwt` (observed 2026-11-07: host-only,
     `Secure; HttpOnly; SameSite=Lax`, seven-day `Max-Age`, a token that does not contain the
     secret); the helper places it host-only (`url`, not `domain`) with those attributes. From then
     on the test browses normally and the browser sends only that cookie, and only to that host.
     Each further preview host (a branch alias, another deployment) gets its own bootstrap. In
     Playwright Test the config sets `trace: 'off'` and no HAR (`recordHar`) for the context that
     bootstraps; a trace, when needed, starts with `context.tracing.start()` after the bootstrap.
     Debug and diagnostic output stays off for the whole run: the dispatcher starts the run with
     `NODE_OPTIONS`, `NODE_DEBUG`, `DEBUG` and `PWDEBUG` unset (the `env -u ...` command above), and
     the helper first disarms Node diagnostic reports for its process, then refuses to send the
     secret when any of the four is set. Node's `http`/`https` debug output prints request headers
     to stderr (Codex round 4), and a diagnostic report prints every environment variable (Codex
     round 5, both 2026-11-08); worker logs and test reporters keep stderr. The run itself never
     passes `--report-*`, `--inspect` or `--trace-*` flags to Node.
   - **Forbidden with the secret:** `setExtraHTTPHeaders` on a context or page and
     `use.extraHTTPHeaders` in a Playwright config, although Vercel's own example uses it, because
     Playwright sends those headers to every origin (fonts, scripts, embeds, analytics); a `route`
     handler that adds the header and calls `route.continue`, because Playwright keeps modified
     headers across redirects, so a preview URL that redirects off-origin carries the secret out;
     and the query-parameter form, which puts the secret into URLs, history, server logs and
     `Referer`. A dummy-secret probe showed the first two leaking and the bootstrap clean in
     Chromium and WebKit (`work/reviews/assets/2026-11-07-bypass-origin-scoped/`).
   - **Scripted HTTP checks** (curl, fetch, urllib) send the header only on a request whose URL is
     the preview origin and follow no redirect (`curl` without `-L`, `--max-redirs 0`, or a
     no-redirect handler); a redirect target is requested as its own step after its origin is
     checked. No verbose or trace output (`curl -v`, `--trace`, an HTTP debug log), and errors are
     reported by status or error class only, never by the raw exception, which can echo the
     request.
   - **Saved artifacts.** Playwright traces, HAR files, `storageState` and network logs capture the
     `_vercel_jwt` cookie (itself a seven-day bypass for that host), and any of them started before
     the bootstrap also captures the secret. Tracing and HAR start only after the bootstrap; all
     four stay inside the run's temporary folder and are never committed, attached to a record or
     quoted into one; screenshots and redacted summaries are what a record keeps.
   - **Minting and rotation.** A project without a secret gets one through the Vercel API
     (`PATCH /v1/projects/{id}/protection-bypass`, body `{"generate":{"secret":"<32 alphanumerics>"}}`)
     from a script that writes the value only to the secrets file and reports length and a
     4-character prefix. If a value ever reached an origin other than the preview's, a log, or any
     saved artifact, rotate it the same day: `{"revoke":{"secret":"<old>","regenerate":true}}`, the
     new key taken from the response and written only to the secrets file, then one bootstrap
     against the latest preview to confirm it. Revoking invalidates the old value on every
     deployment of the project; an app that reads the system variable
     `VERCEL_AUTOMATION_BYPASS_SECRET` at runtime needs a redeploy.
   - **Fallback.** The 23-hour share link (`get_access_to_vercel_url`) remains the fallback for a
     project with no secret, redacted from every saved artifact (a 2026-11-01 sweep found seven
     literal tokens in tracked assets).
6. **Rate limits known.** The brief states the route's limits so a burst of test submissions is
   paced rather than read as a failure.

## Signed-in checks

Signing in to the app under test is agent work, in the app's own test identities, never Frank's
(`standing-requests.md`, boundary 1).

- **Preview, local, staging.** The agent signs in with a test identity: a member or admin account
  created through the app's tested sign-up or seed path with synthetic data, or the preview admin
  credential the agents generated (`openssl rand -base64 24 | ...`) and placed preview-only. The
  credential lives in `~/.secrets/<app>/<name>` at mode 600. The session is established through a
  CLI or API path where one exists (a seeded session cookie minted by the app's own test helper, the
  auth provider's testing token, a sign-in API called from a script that reads the file). Only when
  no such path exists is the credential entered at the app's own sign-in form, under the
  browser-entry exception of the registry row "App test identities and preview credentials":
  synthetic test credential only; the page's origin checked against the exact preview or local host
  before entry and again after any redirect; no network or console capture that records request
  bodies during the sign-in step; Playwright tracing and HAR recording off; paste from the clipboard
  with the keyboard or fill from a script that reads the file, never a value in a tool call;
  `pbcopy </dev/null` afterward. The record says "test identity <name>, session by <path>, credential
  from the secrets file, not in the transcript".
- **Production.** Frank signs in once in his Chrome when the brief lists it. The extension drives
  that tab read-only: page loads, console, network, screenshots, GET requests through page script.
  No form is submitted, no setting changed, no row written, no cookie read or exported, no other
  browser given his session. The record says "Frank's own session, no credential entered by an
  agent". A member-tier app may instead name a production test account in the brief; its rows are
  cleaned up like any test row.
- **Codex blind tests** receive the test identity's name and the path to its secrets file inside
  the dispatcher's worktree brief, never the value; Codex signs in from its own browser context.

## Form submissions

Public forms (contact, apply, lead, request, waitlist) are tested by submission, on previews by
the non-author's blind test and on production by one smoke submission after release.

- **Reserved test identity.** Email `test-<agent>+<run id>@example.com` when nothing needs to be
  delivered (`example.com` is reserved and never delivers); a plus-address on a mailbox a Gmail
  connector reads when the flow must deliver (verification, magic link, alert). Name
  `Test <Agent> <run id>`, company `Test Co <run id>`, phone in the `555-01xx` fictional range, and
  the run id in the message or notes field. Never a real person's name, address or number.
- **Coverage.** Empty submit (browser validation), each required field, bounds (over-long body,
  wrong content type, oversized payload), the honeypot, the no-JS path where one exists, the
  success response and the stored row, the downstream alert or CRM record, and the rate limit.
- **Cleanup by id.** Every stored row's id goes in the record as it is created; afterward each is
  removed by id through the app's admin API or the approved cleanup, never by a broad delete; the
  record ends with before and after counts and confirms no pre-existing row changed.
- **Production smoke.** One submission with the reserved identity and run id; the alert is read in
  the receiving mailbox through its Gmail connector (search by run id, read-only); a CRM lead or
  deal it created is deleted; the stored row is removed by id or left marked as test when the brief
  says so; each sink is named in the record with what was done to it.
- **Sinks that cannot be cleaned.** Where a production form also writes to a third party no agent
  can clean (a mailing list, an external ticket), the brief names it and the smoke uses a sink the
  third party drops, or the step is recorded as a gap; it is never run against a real person's
  record.

## What goes in the rollout record

Per target: tool, browser or OS version (`navigator.userAgent`, simulator runtime), the
deployment id, each check with pass/fail and the screenshot path, console errors (zero is
the bar), and any gap with the method tried. The record is written by the testing agent,
not the builder.
