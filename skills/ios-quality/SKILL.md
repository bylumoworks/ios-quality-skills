---
name: ios-quality
description: Version-aware playbook (checked against the iOS 27 SDK) for building, reviewing and verifying native iOS and iPadOS apps in SwiftUI and UIKit — accessibility (VoiceOver, Dynamic Type, Voice Control), UX patterns (loading/empty/error states, search, undo, menus, haptics, localization), native design (navigation, bars, Liquid Glass, modality, copy), Apple framework gotchas (CloudKit, WidgetKit, App Intents, notifications, extensions) and Xcode verification (schemes, targets, entitlements, simctl). Use it when writing or reviewing an iOS screen or flow, auditing accessibility or polish, stress-testing a layout, migrating to a new Xcode or iOS SDK, integrating an Apple framework, or debugging something that works in Xcode but not on device or in TestFlight — even when the user just says "make it feel native" or "is this accessible". Complements Apple's Xcode 27 skills (SwiftUI, App Intents, resizability, xctrace, test modernization) and defers to them there. Not for macOS-only, web or Android work.
license: MIT
metadata:
  author: Lumo Works
  version: "0.10.0"
  last_verified: "2026-12-05"
  os_version: iOS 27.2
  toolchain: Xcode 27.2
---

# iOS Quality

Rules for apps that work for everyone (accessibility), behave the way iOS users expect (native conventions), stay honest about what they're doing (UX) and use the platform instead of reinventing it (frameworks). This file says how to work; the references hold the detail. Open only what the task needs.

## Choose the mode before any work

- **Audit or design advice:** examine and report; do not edit app or test files. Audit is static by default. Build or run tests only with the user's agreement, in a scratch copy without production credentials. Stop after reporting; a suggested fix is not permission to apply it.
- **Implementation:** edit only when the request authorizes a code change. If the intent is unclear, inspect read-only and ask before editing or running a build.

## Fast lane: a single, well-specified bug

Use this only for an authorized fix to one bug with a stated expected behavior in model, logic or persistence code (no UI, accessibility or system-integration change). In that case, **don't open any reference**. Reproduce it with a unit test that fails for the stated reason, make the smallest fix, keep any behavior the app explicitly promises, run the related test suite, and report: the cause in one sentence, every place the user saw the symptom, the test that failed before and passes now, and what wasn't run. A symptom that *shows* in a widget, Live Activity or notification still belongs here when the fix is in the shared model those surfaces read: assert their derived state in the same unit test. Leave the fast lane if the fix needs UI, accessibility, system-integration or other-target code changes, or if the issue is no longer one well-specified bug. Use the workflow below for work still in scope; ask before widening the repair.

## How to work

1. **Keep the chosen mode and scope.** Follow the rules above throughout, including when you discover another defect.
2. **Anchor on the person's task.** Name the flow as something a person finishes ("log a set and rest before the next"), not a screen. Judge every rule against it: what blocks it, what loses work, what merely looks off.
3. **Read the real path** — the view, its model and handlers, whoever presents it, and every target a system integration crosses (app, widget, extension). Follow the project's conventions unless they cause a finding.
4. **Check two version limits.** The *deployment target* decides which runtime APIs exist (gate with `if #available`). The *toolchain* (`xcodebuild -version`, `SWIFT_VERSION`) decides what compiles; `#available` can't help there. This skill was checked against **Xcode 27.2 / iOS 27.2 SDK / Swift 6.4 (December 2026)**; on a newer SDK, treat "current" claims as possibly stale and trust the installed headers.
5. **Route — open only the matching reference, and inside a long one only the section you need** (each starts with a table of contents; search for the heading):

| Task | Read |
|---|---|
| Build or review a screen | core rules below, then the checklist sections of `references/accessibility.md` and `references/ux-patterns.md` |
| VoiceOver, Dynamic Type, Voice Control, contrast, custom controls | `references/accessibility.md` |
| Loading/empty/error, forms and validation, search, undo, menus, haptics, localization, keyboard, drafts | `references/ux-patterns.md` |
| Navigation, bars, Liquid Glass, sheets, colors, copy, iPad layout | `references/design-checklist.md` |
| An Apple framework | `references/frameworks/<topic>.md` (list below) |
| New SDK, deprecations, old code | `references/whats-new-ios27.md`, `references/modernization.md`, `scripts/legacy-api-scan.sh` |
| Works in Xcode but not on device, wrong scheme/target/entitlement, reproducing a bug, which evidence proves a claim | `references/verification.md` |
| simctl, launch arguments, plist keys, memory/launch debugging | `references/debugging-toolbox.md` |
| Tests: XCTest → Swift Testing, UI tests, flaky tests, accessibility audits | `references/testing.md` |
| Slow or janky screens, launch time, leaks, Instruments | `references/performance.md` |
| App Store submission | `references/release-readiness.md` |

Frameworks: `swiftdata`, `cloudkit`, `widgetkit`, `app-intents-shortcuts`, `notifications`, `spotlight`, `quick-actions`, `url-schemes-universal-links`, `share-action-extensions`, `multiple-windows-scenes`, `security-privacy`, `safari-services`, `maps`, `drag-and-drop`, `dark-mode-materials`, `low-power-and-thermal`, `live-photos`, `machine-learning`, `pencilkit`, `visionkit`, `app-clips`, `airprint-airdrop`.

6. **Do the work in the shape asked for.**
   - *Review:* group by severity — **blocks the task or loses work**, **feels non-native**, **modernize**. Each finding: file:line, who hits it, how to reproduce, the fix. Mark preferences as design choices.
   - *Audit-and-fix:* rank by harm × reach. The step repeated most (saving an item, the primary button) outranks a rare edge case; a control that is invisible or silent to a whole group (large text, VoiceOver) outranks polish. Before calling something a defect, check it isn't an intentional system convention (see "Not defects" below).
   - *Build or fix:* smallest durable change through the existing entry points; don't rewrite working code or add unrequested features — list them as suggestions.
   - Habits that decided real-app comparisons: **fix the pattern** (grep for every occurrence of the defective pattern, fix those you can show share it); **carry everything over** when replacing a component (modifiers, focus, keyboard, identifiers used by UI tests); **read your own screenshots** and report any defect they show.
7. **Match verification to the mode and risk.** In an audit, report what the allowed checks support and mark unverified findings. For a fix, show the failure before the change and the same steps passing after. Tie each claim to evidence that tests it (a unit test proves logic, a screenshot proves layout, not VoiceOver). Levels: *light* (read, typecheck, run the relevant unit test) for non-visual changes; *targeted* (check the affected UI or accessibility behavior; for layout or text changes, run at default and the largest accessibility size; add a lasting UI test for each changed interaction where the project has UI tests) for UI/accessibility changes; *full* (wider suites, edge variations) for migrations, shared components, lost-work or security fixes. After editing tests, finish with one run of every touched test class and report that run, not a sum of partial runs; if a failure looks unrelated, show it on the original build. Read logs as summaries; open full logs only on failure. Never describe an unrun check as passed.
8. **Report for a non-specialist.** Per fix: *What changed for the user*, *How it was checked*, *Still open*. Don't let one passing check sound like a verdict on the whole app.

## Core rules

**Accessibility**
- Concise, localized `accessibilityLabel` on every meaningful element (no role word, no state); state in the value, outcome in the hint. Icon-only buttons always labelled; decorative images hidden.
- Group composite rows into one element; re-expose secondary actions with `.accessibilityAction(named:)`. Custom value controls are adjustable.
- No gesture-only functionality.
- Text styles, never fixed sizes, for content; wrap text and switch stacks at accessibility sizes. Re-check colors in every layout you switch to: a prominent button on a custom light tint needs a dark foreground.
- Results of an action that happen off-screen or silently (a validation error, a timer ending, a save) must be visible where the user is looking and announced to VoiceOver.
- Respect Reduce Motion / Transparency, Increase Contrast, Differentiate Without Color. Tap targets ≥ 44×44 pt.

**Native feel**
- System components first (`NavigationStack`, `TabView`, `.toolbar`, `.searchable`, `List`, `.sheet`, `.confirmationDialog`, `ContentUnavailableView`, `ShareLink`); on iOS 26+ let bars render their own glass.
- Semantic colors; size classes, not idiom checks; safe areas; every modal has a visible way out.

**UX**
- Async screens model loading, content, empty and error; refresh keeps content; stale responses never overwrite newer ones.
- Nothing slow on the main thread. Destructive actions confirmed or undoable.
- Human, specific copy that promises only what the code guarantees; formatters and String Catalogs for every new string, in all of the app's languages.
- Sparing, meaningful haptics.

**Not defects (common false alarms)**
- Toolbar/navigation-bar items keep a fixed size at accessibility text sizes, like system bar items; offer the Large Content Viewer for custom ones instead of scaling them.
- Close/Done that keeps persisted work isn't data loss; an adaptive layout that moves controls at large sizes is intentional.
- Values the app deliberately doesn't prefill (offered through an explicit action) are a product choice, not a bug.

**Code**
- SwiftUI-first with Observation and Swift concurrency; UIKit through representables only where needed. Previews for large type, dark mode, empty/error and long strings.

## Verifying your work

- Typecheck against the real SDK and target: `xcrun swiftc -typecheck -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios17.0-simulator File.swift`.
- UI changes: largest text size via `xcrun simctl ui <device> content_size accessibility-extra-extra-extra-large`, dark mode, and `performAccessibilityAudit()` in a UI test where the project has UI tests.
- `scripts/legacy-api-scan.sh <path>` for legacy APIs (hints, not verdicts).

## Worked examples and sources

The `ios-quality-skills` repository also has a runnable lab (`lab/`, `docs/RECIPES.md`) with broken and repaired versions of common flows and the tests that tell them apart; read a matching recipe before writing your own fix. Without the repository, the references are enough.

Inspired by Jordan Morgan's *A Best-in-Class iOS App* (58th edition), offered free with its companion project at bestinclassiosapp.com. Written independently — no text, code or assets from the book — and not affiliated with or endorsed by the author. Items marked "verify" couldn't be checked locally. Apple's documentation, the HIG and the installed SDK win any conflict.
