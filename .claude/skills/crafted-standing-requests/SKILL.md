---
name: crafted-standing-requests
description: Load the Crafted & Company standing-requests list before deciding that something needs Frank. Use before writing any "Needs from Frank" line, when a task needs a sign-in to the app under test, a form submission test on a preview or production, a preview env or protected-preview fix, a provider console step inside a session Frank opened, a check that a test email arrived, or when the session's permission check refuses an allowed step. Trigger on "can you log in", "test the form", "the preview is not configured", "needs Frank", "ask Frank to", "I'll leave that for Frank", or any closing report.
---

Read `standing-requests.md`. It lives at `.governance/patterns/standing-requests.md` in an app checkout, `docs/patterns/standing-requests.md` in the spine checkout (`~/Crafted & Company/Code/CraftedAndCo`), or `${CLAUDE_PLUGIN_ROOT}/docs/patterns/standing-requests.md` when this skill is loaded from the `crafted-spine` plugin. Use the first that exists.

It is the list of requests that are handled without a question to Frank, each with who does it, how, and what stays his, bounded by four rules: agents never act as Frank (his passwords, 2FA, consent, cookies and identity accounts stay his), test data is marked and reversible, every credential an agent creates moves by blind relay and is never a value in a tool call, and nothing reaches a person outside the two agents.

Before any line goes under **Needs from Frank**, probe whether the thing is already reachable (an open tab in his Chrome, a signed-in CLI, a connector, a test identity the agents own). Only what the probe cannot reach goes on the list, in one line naming the sign-in and the URL.

Test mechanics (reserved identities, cleanup by id, preview readiness, how a credential is entered without landing in the transcript) are in `acceptance-testing.md` beside it; tool rows are in `tool-capability-registry.md`.
