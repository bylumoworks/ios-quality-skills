---
description: Fix an authorized iOS or iPadOS bug or quality defect end to end. Reproduces the failure first, fixes the pattern everywhere it occurs within the agreed scope, carries over every behavior of any replaced component, verifies with the same steps, and reports what was proven at which evidence tier.
argument-hint: "[bug, symptom or audit finding to fix]"
disable-model-invocation: true
---

Invoke the ios-quality skill and apply its mode guard before choosing a workflow. Use **fix mode** only if the request authorizes edits and does not limit the work to review. For audit-only requests, report findings and stop; do not edit, build or run tests unless separately authorized for that action.

Defect to fix: $ARGUMENTS
If nothing is named, ask for the symptom (what the person did, what they expected, what happened) before changing code.

If the authorized fix meets the skill’s fast-lane criteria, use that shorter workflow. Otherwise, use the ordered steps below and stop rather than widen the repair without approval:

1. **Reproduce first.** Write the failure as something a person can observe, then reproduce it with fixed steps, a failing unit test or a UI test. If you cannot reproduce it, say so and state which build, target, scheme or device you tried before guessing at a fix.
2. **Find every occurrence.** Identify the pattern behind the defect (a modifier, type, call or missing guard) and search the whole project for it. Fix only occurrences proven to share the defect and within the authorized scope; list what you leave and why.
3. **Carry over replaced behavior (only if replacing a component).** Before replacing a component, list the old component's modifiers and behaviors (input traits, submit handling, focus, content type, accessibility labels/hints/identifiers used by UI tests) and reapply each or say why it is dropped. Diff your change against the original and confirm every removed line was meant to go.
4. **Keep the repair small.** Use the existing entry points, data model and conventions. Do not adopt newer APIs or refactor unrelated code inside the fix; list that separately.
5. **Verify.** Run the same reproduction steps and show them passing, plus the ordinary path and the variation most likely to break the promise (undo after the list changed, cancel halfway, offline, large text, VoiceOver, launch from the Home Screen instead of Xcode). Typecheck or build against the project's real SDK and deployment target where applicable. For UI or accessibility changes, use the skill’s targeted or full verification; do not add UI checks to a purely non-visual fix.

Report (Markdown):
- **Defect** — observable result before the fix, and how it was reproduced.
- **Changes** — each file and what changed; every occurrence of the pattern fixed or left.
- **Carried-over behavior** (if replacing a component) — what the replaced component did and where each behavior now lives.
- **Evidence** — every check you ran with its tier (code reading, unit test, simulator build, simulator UI test or audit, physical device, live App Store) and the result. Never describe an unrun check as passed.
- **Still needs** — device, account, service or human checks that remain.
