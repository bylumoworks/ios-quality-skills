---
description: Read-only quality audit of an iOS or iPadOS screen, flow or whole app. Reports accessibility, native-design, UX and modernization findings grouped by severity, each with file:line, who is affected, repro steps and fix, plus self-contained fix plans another agent can execute. Never edits code.
argument-hint: "[screen, flow, folder or symptom to audit]"
disable-model-invocation: true
---

Invoke the ios-quality skill and follow its SKILL.md in **audit mode**.

Scope: $ARGUMENTS
If no scope is given, audit the flows a person uses most often (find the app's entry point and its top-level tabs or navigation) and say which ones you covered.

Rules for this mode:
- Read-only and static by default. Do not edit, create, move or delete files in the project. Do not change build settings, schemes or simulators. Reading code and running inspection-only commands (`xcodebuild -list`, `-showBuildSettings`, `plutil -p`, the skill's `scripts/legacy-api-scan.sh`) is fine.
- Do not build or run tests unless the user agrees: a build can execute the project's own script phases and package plugins. If the user agrees, build a scratch copy of the project into a temporary derived-data folder, without production keys or credentials, and say so in "Scope and evidence".
- Report the uncertain occurrences of a pattern separately from the confirmed ones (the same call can be deliberate elsewhere).
- Name each audited flow as a task a person finishes, and read the real code path for it: view, model, action handlers, presenter and every target it crosses.
- Determine the deployment target and the toolchain before calling anything "deprecated" or "missing"; a finding that only applies to newer OS versions must say so.

Output contract (Markdown, in this order):

1. **Scope and evidence** — flows covered, deployment target, toolchain, and which checks you actually ran (code reading, scan, build, simulator, device). Nothing unrun is described as passed.
2. **Findings**, grouped under three headings in this order: `Blocks the task or loses work`, `Feels non-native`, `Modernize`. Within a group, order by harm × reach. Each finding:
   - one-line title
   - `file:line` (every occurrence if it is a repeated pattern, or the search you used to find them)
   - **Who is affected** (for example "VoiceOver users", "anyone offline", "people with large text sizes", "iPad in split view")
   - **Repro** — fixed steps or the test that would fail
   - **Fix** — the concrete change, in the project's own conventions
   - mark pure preferences as `design choice`, not defects
3. **Fix plans** — one block per finding (or per pattern) that a different agent with no access to this conversation could execute on its own: goal, files to touch, exact change, behavior of any replaced component that must be carried over, how to verify (command or steps), and what still needs a device or account.
4. **Not checked** — what you could not verify and why.
