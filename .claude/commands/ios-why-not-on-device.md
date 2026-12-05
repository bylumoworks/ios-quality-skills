---
description: Diagnose an iOS feature that works when run from Xcode or in previews but not from the Home Screen, on a device or in TestFlight. Compares schemes, launch arguments, targets, embedded extensions, entitlements and the built product's Info.plist to find every cause, then gives device verification steps.
argument-hint: "[what works where, and what fails where]"
disable-model-invocation: true
---

Invoke the ios-quality skill and follow its SKILL.md in **diagnosis mode**, using its `references/verification.md` (sections 2–5 and the evidence tiers) and `references/debugging-toolbox.md`.

Symptom: $ARGUMENTS
If the symptom is vague, restate it as an observable result ("the widget is missing from the gallery after installing from TestFlight") before investigating.

Work through the build that owns the behavior, in this order, and keep going after the first cause; these failures usually have more than one:
1. **Which build.** Workspace vs project, scheme and its `BlueprintName`, configuration (Debug vs Release), run destination. Compare the scheme's Run action with how the failing build is produced (Archive, TestFlight, Home Screen launch).
2. **Scheme-only inputs.** Launch arguments, environment variables, StoreKit configuration, simulated location, language/region and diagnostics that exist only when launched from Xcode.
3. **Target membership and embedding.** Is every file compiled into the target that needs it (app, widget, extension, App Clip)? Is the extension embedded in the built app's `PlugIns/` or `Extensions/`? For widgets, does the active `WidgetBundle` return it?
4. **Built product.** Inspect what was actually built, not the source settings: `plutil -p` on the app's and each extension's Info.plist, and `codesign -d --entitlements -` on each binary. Compare App Groups, associated domains, `aps-environment`, iCloud containers and keychain groups across app and extensions, and between Debug and Release.
5. **Runtime.** Data the feature reads at launch (shared container, first-launch registration, timeline reloads), and anything that only happens when the app was launched by Xcode.

Do not change code or project settings unless the user asked for a fix; propose the changes.

Output (Markdown):
- **Observable result** — what works where, what fails where.
- **Causes**, most likely first: evidence (`file:line`, plist key, entitlement or command output), why it explains the symptom, and the fix.
- **Commands run** and their relevant output.
- **Device verification** — exact steps to confirm on a device or TestFlight build (fresh install, launch from the Home Screen, app terminated where relevant), and the evidence tier each step reaches.
