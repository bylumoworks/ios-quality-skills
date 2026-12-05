---
name: ios-quality
description: Version-aware playbook (checked against the iOS 27 SDK) for building, reviewing and verifying native iOS and iPadOS apps in SwiftUI and UIKit — accessibility (VoiceOver, Dynamic Type, Voice Control), UX patterns (loading/empty/error states, search, undo, menus, haptics, localization), native design (navigation, bars, Liquid Glass, modality, copy), Apple framework gotchas (CloudKit, WidgetKit, App Intents, notifications, extensions) and Xcode verification (schemes, targets, entitlements, simctl). Use it when writing or reviewing an iOS screen or flow, auditing accessibility or polish, stress-testing a layout, migrating to a new Xcode or iOS SDK, integrating an Apple framework, or debugging something that works in Xcode but not on device or in TestFlight — even when the user just says "make it feel native" or "is this accessible". Complements Apple's Xcode 27 skills (SwiftUI, App Intents, resizability, xctrace, test modernization) and defers to them there. Not for macOS-only, web or Android work.
license: MIT
metadata:
  author: Lumo Works
  version: "0.9.0"
  last_verified: "2026-12-05"
  os_version: iOS 27.2
  toolchain: Xcode 27.2
---

# iOS Quality

A best-in-class iOS app is not just correct: it works for everyone (accessibility), behaves the way iOS users expect (native conventions), stays responsive and honest about what it is doing (UX), and uses the platform's own features instead of reinventing them (frameworks). This skill holds condensed, modernized rules for all four. Most of the value is in the references; this file tells you how to work and which reference to open.

## How to work

0. **Know the mode.** A read-only audit, a design decision and an implementation are different jobs. Don't edit the project unless you were asked to change code; in an audit, report and propose. A read-only audit is static by default: building can run the project's own script phases, so only build when the user agrees, and then in a scratch copy without production credentials.

1. **Anchor on the person's task.** Name the flow being built or reviewed as something a person finishes ("mark a recipe as favorite and find it again", "share a ticket with a friend"), not as a screen. Rules are judged against that task: what blocks it, what risks losing their work, what merely looks off.

2. **Read the real path through the code.** The view, its model and action handlers, whoever presents it, and — for system integrations — every target the flow crosses (app, widget, extension, App Clip). Note the UI framework and the project's own conventions; follow them unless they cause a finding.

3. **Check versions — two different limits, and the date this skill was written.**
   - *Deployment target* (`IPHONEOS_DEPLOYMENT_TARGET`, or `platforms:` in `Package.swift`) decides which **runtime** APIs exist on users' devices. Gate newer APIs with `if #available` / `@available`.
   - *Toolchain* (`xcodebuild -version`, `swift --version`, `xcrun --sdk iphoneos --show-sdk-version`, `swift-tools-version`, `SWIFT_VERSION`) decides what **compiles**. Newer language features (`@concurrent`, other Swift 6.2+ features) and APIs from a newer SDK fail to build on an older Xcode, and `#available` cannot help. If you can't determine the toolchain, don't use them in shared code — use the widely available alternative and mention the newer option in prose.
   - This skill was last checked against **Xcode 27.2 / iOS 27.2 SDK / Swift 6.4 (December 2026)**. If the installed SDK is newer than that, assume some guidance is stale: read `references/whats-new-ios27.md` as the baseline and check Apple's release notes for the newer version before relying on "current" claims. Prefer what the installed SDK headers/swiftinterfaces say over this skill.

4. **Open only the references the task needs:**

| Task | Read |
|---|---|
| Build or review any screen | the core rules below, then the checklist sections of `references/accessibility.md` and `references/ux-patterns.md` |
| Accessibility audit / VoiceOver, Dynamic Type, Voice Control, Switch Control, custom controls | `references/accessibility.md` |
| Lists, loading/empty/error states, search, undo, menus, haptics, text, SF Symbols, sharing, paywalls, localization, keyboard/pointer, launch and scroll performance | `references/ux-patterns.md` (use its table of contents) |
| Navigation structure, bars, Liquid Glass, sheets/modality, colors, copy, gestures, iPad layout | `references/design-checklist.md` |
| Integrating an Apple framework | `references/frameworks/<topic>.md` — list below |
| Adopting new SDK features, raising the deployment target, "is this still current?" | `references/whats-new-ios27.md`, then `references/modernization.md` |
| Old code, tutorials, deprecation warnings | `references/modernization.md` and run `scripts/legacy-api-scan.sh` |
| Works in Xcode but not from the Home Screen, widget missing from gallery, extension never returns, wrong scheme/target/entitlement, reproducing a bug | `references/verification.md` |
| Simulator automation, launch arguments, plist keys, memory/launch debugging | `references/debugging-toolbox.md` |
| Writing or fixing tests, flaky tests, XCTest → Swift Testing, UI tests, accessibility audits in tests, StoreKit tests | `references/testing.md` |
| Slow, hanging or janky screens, launch time, memory leaks, Instruments/xctrace, signposts, MetricKit | `references/performance.md` |
| Preparing an App Store submission: privacy manifest, purpose strings, account deletion, restore purchases, export compliance, metadata, review notes | `references/release-readiness.md` |

Framework references: `swiftdata` (models, schema versions, migrations, sharing a store with extensions), `cloudkit` (incl. CKSyncEngine), `widgetkit`, `app-intents-shortcuts`, `notifications`, `spotlight`, `quick-actions`, `url-schemes-universal-links`, `share-action-extensions`, `multiple-windows-scenes`, `security-privacy`, `safari-services`, `maps`, `drag-and-drop`, `dark-mode-materials`, `low-power-and-thermal`, `live-photos`, `machine-learning`, `pencilkit`, `visionkit`, `app-clips`, `airprint-airdrop`. When a flow crosses areas (a refresh that also moves VoiceOver focus), read both.

5. **Do the work in the shape asked for.**
   - *Review:* group findings by severity — **blocks the task or loses work** (control unreachable with VoiceOver, text clipped at large sizes, gesture-only action, crash, silent data loss), **feels non-native** (custom bar fighting the system, chevron on a modal row), **modernize** (legacy API with a drop-in replacement). For each: file:line, who hits it (e.g. "VoiceOver users", "anyone offline"), how to reproduce, the concrete fix. Mark a pure preference as a design choice, not a defect.
   - *Build or fix:* make the change through the existing entry points and data model; apply the core rules while writing — far cheaper than auditing afterward. Prefer the smallest durable repair that keeps the project's conventions; don't rewrite working code just to adopt a newer API inside a bug fix — list modernization separately. Don't add features nobody asked for; list them as suggestions instead.
   - *Design question:* compare options against the person's task and give a concrete scenario that would settle it.
   - *Audit-and-fix passes on a real app:* rank by harm × reach — a lost draft on four editors outweighs a polish issue on one screen.

   Three habits that decide whether a fix actually helps (each was the deciding factor in a real-app comparison):
   - **Look for the pattern, fix what is shown to share the bug.** When a defect comes from a pattern — a sheet with no unsaved-draft guard, a hand-rolled search field, raw `error.localizedDescription` in UI, a one-tap destructive menu item — search for every other occurrence (grep the modifier, type or call). Fix the ones you can show carry the same defect; list the uncertain ones with their location and why (the same call can be a deliberate choice elsewhere, e.g. an older-OS path or a different target). Fixing one of four affected screens leaves three quarters of the harm.
   - **Carry over everything when replacing a component.** Before swapping a custom view for a system one (`TextField` → `.searchable`, custom sheet → `.sheet`, custom row → `List` row), list the old one's modifiers and behaviors — `.autocorrectionDisabled()`, `.textInputAutocapitalization`, keyboard type, `.submitLabel` / `.onSubmit`, `.textContentType`, focus handling, `accessibilityIdentifier`s used by UI tests, labels and hints — and reapply each or say why it's dropped. Then diff your change against the original and check every removed line was meant to go.
   - **Read your own screenshots as a reviewer.** Every screenshot you take is evidence: overlapping or clipped controls, truncated labels and words broken mid-word at accessibility sizes are findings — on screens you changed *and* ones you merely passed through. Report them even if you don't fix them; never present a screenshot that shows a defect without naming the defect.

6. **Reproduce first, then test the consequence.** Before changing code, reproduce the failure with a fixed sequence of steps (or a unit test that fails), so you can show the same steps passing afterwards — along with the ordinary path. For every promise the UI makes, try the variation most likely to break it: undo a delete and check the item returns *to the same place*; refresh while VoiceOver is on a row; cancel halfway; go offline; switch accounts; open the same item in two windows; launch from the Home Screen instead of Xcode. Tie each claim to the evidence that actually tests it — a DST bug is proven by a unit test with a fixed time zone, not by a screenshot; a screenshot proves layout, not VoiceOver focus (see the claim → evidence table in `references/verification.md`). Never describe an unrun check as passed, and name what still needs a device, account or service.

7. **Spend verification where the risk is.** Match effort to what could go wrong, not to a fixed ritual:
   - *Light* (default for small, non-visual changes and read-only reviews): read the code, typecheck or build once, run the most relevant unit test.
   - *Targeted* (UI, layout, accessibility or text changes): add one simulator run of the affected screen at the default size and the largest accessibility size; UI-test the changed interaction.
   - *Full* (data migration, shared components used across many screens, lost-work or security fixes, or when the user asks): run the wider test suites and the extra variations from step 6.
   Keep raw logs on disk and read summaries first (test name, first meaningful error, result); open full logs only on failure. Reuse one build for several test runs. Say which level you used and why; the user can ask for a lighter or stricter pass.

8. **Report so a non-specialist can act on it.** Lead with plain language, then technical detail. For each fix: *What changed for the user* ("the Save button now wraps to two lines and stays tappable in a narrow iPad window"), *How it was checked* (the test or run, and the setting), *Still open* (e.g. "VoiceOver order not yet tried on a device"). Don't let one passing check sound like a verdict on the whole app ("accessible", "ready for the App Store").

## Core rules (apply to nearly every screen)

**Accessibility**
- Every interactive or meaningful element has a concise, localized `accessibilityLabel` (what it is — no role word like "button", no state). State goes in the value, outcome in the hint, and only when not obvious.
- Images: decorative → `.accessibilityHidden(true)` / `Image(decorative:)`; meaningful → label. Icon-only buttons always get a label.
- Group composite rows (`.accessibilityElement(children: .combine)` or one label) so VoiceOver reads one sensible item; re-expose secondary actions with `.accessibilityAction(named:)`.
- Custom value controls (ratings, sliders, steppers) are one element with a value and `.accessibilityAdjustableAction`.
- No gesture-only functionality: every swipe, long-press, drag or shake has a visible or accessibility-action alternative routed through the same code path (same confirmation, same undo).
- Use text styles (`.body`, `.headline`, …) or `.custom(_:size:relativeTo:)`; never fixed sizes. Let text wrap; switch HStack→VStack at accessibility sizes (`dynamicTypeSize.isAccessibilitySize` or `ViewThatFits`).
- Respect Reduce Motion, Reduce Transparency, Increase Contrast, Differentiate Without Color.
- Tap targets at least 44×44 pt.

**Native feel**
- Use system components first: `NavigationStack`/`NavigationSplitView`, `TabView`, `.toolbar`, `.searchable`, `List`, `.sheet` + detents, `.confirmationDialog`, `ContentUnavailableView`, `ShareLink`. Custom versions lose accessibility, keyboard, pointer, Liquid Glass styling and future OS improvements for free.
- On iOS 26 and later, let system bars, tab bars and toolbars render their own glass material; don't paint opaque backgrounds behind them or simulate glass by hand.
- Semantic colors (`.primary`, `.secondary`, `Color(.systemBackground)`, `.tint`) so Dark Mode, Increase Contrast and theming just work. Keep the palette small.
- Size classes, not device idiom checks, for layout; iPad windows resize freely. Respect safe areas.
- Modals always have a visible way out (Cancel/Done/close), with `.confirmationAction` / `.cancellationAction` placements.

**UX**
- Every async screen models four states: loading, content, empty, error. Empty and error states explain what happened and offer the next action. A refresh keeps existing content visible; an old response never overwrites a newer one.
- Never block the main thread: no synchronous I/O, decoding or large image work on it; downsample images to display size.
- Destructive actions are confirmed or undoable — prefer undo over "are you sure?".
- Copy is human, specific and actionable ("Couldn't save — you're offline. We'll retry when you reconnect."), never raw error codes, and only promises what the code actually guarantees. Format dates, numbers, currency and plurals with formatters / String Catalogs.
- Haptics are sparing and meaningful (`.sensoryFeedback` on success/failure/selection), never on every tap.

**Code**
- SwiftUI-first with Observation (`@Observable`, `@State`, `@Environment(Type.self)`), Swift concurrency (`.task`, `async/await`, `@MainActor`), `#Preview`. Drop to UIKit through representables only for what SwiftUI can't do.
- Previews cover the hard cases: large Dynamic Type, dark mode, empty/error state, right-to-left, long localized strings.

## Worked examples

The `ios-quality-skills` repository that ships this skill also contains a runnable lab (`lab/`, recipes in `docs/RECIPES.md`): each recipe shows a broken and a repaired implementation of the same flow side by side, with unit and UI tests that tell them apart — late search results, undo after the list changes, weekly events across a DST change, migrating records with duplicate labels, VoiceOver focus on a form error, actions at large text sizes, UIKit control state, locale/RTL, split-view selection after a sheet closes, and widget/deep-link routing. When one of those matches the task, read the recipe and its test before writing your own fix. If only this skill folder is installed, the lab is not available; the references alone are enough.

## Verifying your work

- Typecheck what you write against the project's real SDK and deployment target, e.g. `xcrun swiftc -typecheck -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" -target arm64-apple-ios17.0-simulator File.swift` (add `-swift-version 5` if the project is still in Swift 5 mode).
- Run `scripts/legacy-api-scan.sh <path>` (add `--summary` for counts, `--strict` to fail CI). Treat hits as hints: the deployment target may justify a legacy call.
- For UI changes, if the iOS Simulator tools are available: launch the app, check the screen at the largest accessibility text size (`xcrun simctl ui booted content_size accessibility-extra-extra-extra-large`), in dark mode, and inspect accessibility labels. Add `performAccessibilityAudit()` to a UI test when the project has UI tests.
- `references/verification.md` covers build/target/scheme problems; `references/debugging-toolbox.md` covers simctl recipes.

## Notes on sources and freshness

Inspired by Jordan Morgan's *A Best-in-Class iOS App* (58th edition), which the author offers free, with its companion Xcode project, at bestinclassiosapp.com. The guidance here is written independently — no text, code, images or assets from the book are included — and was checked against the Xcode 27.2 SDK in December 2026. This project is not affiliated with or endorsed by the author. Items still marked "verify" are facts that could not be checked locally (numbers, review rules, runtime behavior) — confirm them in Apple's documentation before relying on them. Apple's documentation, the Human Interface Guidelines and the installed SDK win any conflict with this skill.
