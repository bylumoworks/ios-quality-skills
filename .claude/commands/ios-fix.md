---
description: Fix an iOS or iPadOS bug or quality defect end to end. Reproduces the failure first, fixes the pattern everywhere it occurs, carries over every behavior of any replaced component, verifies with the same steps, and reports what was proven at which evidence tier.
argument-hint: "[bug, symptom or audit finding to fix]"
disable-model-invocation: true
---

Invoke the ios-quality skill and follow its SKILL.md in **fix mode**.

Defect to fix: $ARGUMENTS
If nothing is named, ask for the symptom (what the person did, what they expected, what happened) before changing code.

Work in this order and do not skip a step:

1. **Reproduce first.** Write the failure as something a person can observe, then reproduce it with fixed steps, a failing unit test or a UI test. If you cannot reproduce it, say so and state which build, target, scheme or device you tried before guessing at a fix.
2. **Find every occurrence.** Identify the pattern behind the defect (a modifier, type, call or missing guard) and search the whole project for it. Fix all of them, or list each one you leave and why.
3. **Carry over replaced behavior.** Before swapping a custom component for a system one, list the old component's modifiers and behaviors (input traits, submit handling, focus, content type, accessibility labels/hints/identifiers used by UI tests) and reapply each or say why it is dropped. Diff your change against the original and confirm every removed line was meant to go.
4. **Keep the repair small.** Use the existing entry points, data model and conventions. Do not adopt newer APIs or refactor unrelated code inside the fix; list that separately.
5. **Verify.** Run the same reproduction steps and show them passing, plus the ordinary path and the variation most likely to break the promise (undo after the list changed, cancel halfway, offline, large text, VoiceOver, launch from the Home Screen instead of Xcode). Typecheck or build against the project's real SDK and deployment target.

Report (Markdown):
- **Defect** — observable result before the fix, and how it was reproduced.
- **Changes** — each file and what changed; every occurrence of the pattern fixed or left.
- **Carried-over behavior** — what the replaced component did and where each behavior now lives.
- **Evidence** — every check you ran with its tier (code reading, unit test, simulator build, simulator UI test or audit, physical device, live App Store) and the result. Never describe an unrun check as passed.
- **Still needs** — device, account, service or human checks that remain.
