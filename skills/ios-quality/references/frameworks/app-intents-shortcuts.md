# App Intents, App Shortcuts, Controls

> If Apple's `app-intents-specialist` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for writing and reviewing intent code (execution model, entities and queries, `AppEnum`, parameters and summaries, dependencies, errors, donation, localization, phrases, URL representation, configuration intents); this file keeps the adoption checklist, the gotchas that cause real bugs, and testing/debugging.
> If Apple's `app-intents-whats-new-27` skill is installed, prefer it for iOS 26/27 APIs (supported modes, snippets, schemas, on-screen entities, Spotlight indexing, relevance, `AppIntentsTesting`).

Purpose: expose the app's key actions and content to Siri, Spotlight, Shortcuts, widgets, Controls, the Action Button, and Apple Intelligence from one Swift-only definition.

Min iOS: 16 (App Intents, App Shortcuts). Interactive widgets via intents: 17. `IndexedEntity` / Spotlight entity indexing, Controls (`ControlWidget`), assistant schemas: 18. Interactive snippets and further Apple Intelligence integration: 26 (verify specifics). New App Schema domains (calendar, audio, notes/reminders…), `.system.searchInApp`, `AppIntentsTesting`: 27. Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [App Intents](https://developer.apple.com/documentation/appintents) · [HIG: App Shortcuts](https://developer.apple.com/design/human-interface-guidelines/app-shortcuts) · [iOS 27 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes)

Use SiriKit (Intents framework) only for domains App Intents doesn't cover yet (messaging, VoIP calling, payments, CarPlay-type car commands, workouts, media in some cases); verify per domain each year. In iOS 27 the SiriKit notes and lists/tasks intents (`INCreateNoteIntent`, `INAddTasksIntent` and related) are deprecated; Apple points to the Notes or Reminders App Schema domains instead.

## App Schemas (iOS 18 macros, new domains in iOS 27)

- `@AppIntent(schema:)` / `@AppEntity(schema:)` / `@AppEnum(schema:)` conform to a system shape so Siri can act without fixed phrases. iOS 27 adds domains (calendar, audio, notes/reminders) and `.system.searchInApp` (old search schema deprecated); `.calendar.deleteEvents` was renamed `.calendar.deleteEvent`. Check names with code completion; adoption detail is in Apple's `app-intents-whats-new-27`.
- Annotate on-screen content (`.appEntityIdentifier(_:)`, iOS 18.4+) so "Ask Siri" and the assistant can refer to what the user sees.

## Checklist

- [ ] Each intent has a literal `title`, `@Parameter`s and `perform() async throws -> some IntentResult & …`, returning the matching `.result(...)`.
- [ ] Intents keep a no-argument `init()`. Adding a convenience init (for `Button(intent:)`) removes the synthesized one; write `init() {}` too.
- [ ] One `AppShortcutsProvider`; at most 10 `AppShortcut`s (builder order = display order), each with `shortTitle` + `systemImageName`, every phrase containing `\(.applicationName)`. Phrases interpolate only `AppEnum`/`AppEntity` parameters; call `updateAppShortcutParameters()` when the entity set changes.
- [ ] App Shortcuts are quick and work without opening the app; use `supportedModes` (iOS 26+) to require the foreground, `openAppWhenRun` only on older targets.
- [ ] Content is modeled as `AppEntity` + `EntityQuery` (`EntityStringQuery` for search, `IndexedEntity` for Spotlight); fixed choices are `AppEnum` with `caseDisplayRepresentations`.
- [ ] Domain logic lives in a shared module used by app, widget and intents; services injected with `AppDependencyManager` + `@Dependency` are registered early (app init) and also in the widget extension if intents run there.
- [ ] Widget-only or internal intents set `isDiscoverable = false`.
- [ ] Shortcuts are promoted in UI (`SiriTipView` / `ShortcutsLink`; UIKit `SiriTipUIView` / `ShortcutsUIButton`) and in-app actions are donated.
- [ ] Titles, phrases (`AppShortcuts.xcstrings`) and parameter titles are localized literals.
- [ ] Destructive intents ask for confirmation; required parameters prompt instead of failing.

## Gotchas

- Lead the `perform()` return type with `some IntentResult`. A type built only from `ReturnsValue<…> & ProvidesDialog` was reported to compile while `perform()` never ran (verify on current SDK).
- Intent metadata is extracted at build time; computed or runtime strings for titles, phrases and parameter titles don't appear. Missing shortcuts usually mean a metadata extraction warning in the build log (`appintentsmetadataprocessor`), a phrase without `.applicationName`, or more than 10 shortcuts.
- `perform()` is not main-actor and can run in the background, in the app or in an extension. Don't assume UI exists or touch `UIApplication` from shared code; hop to the main actor for UI state.
- Intents in an extension or package must be visible to the metadata processor of the right target (`AppIntentsPackage`, iOS 17+).
- App Shortcuts appear right after install, but Siri phrase recognition can lag; Spotlight/Shortcuts show them first.
- Controls (iOS 18) live in the widget extension: `ControlWidgetButton(action:)` / `ControlWidgetToggle(isOn:action:)` with `SetValueIntent`; reload with `ControlCenter.shared.reloadControls(ofKind:)`.
- `Button(intent:)` / `Toggle(isOn:intent:)` work in app UI too, so one intent can be the single entry point for an action.
- Spotlight: keep the entity index in sync on delete (`deleteAppEntities(identifiedBy:ofType:)`); stale entities open dead content.
- `ShortcutTileColor` is a fixed enum; no custom colors.

## Testing/debugging

- Run the app once, open the Shortcuts app (simulator or device): your App Shortcuts appear under the app. Add an action to a shortcut, run it, and break in `perform()`.
- Xcode: Product > App Shortcuts Preview to test phrase matching without speaking (verify menu location).
- `AppIntentsTesting` (Xcode 27, iOS 27 runtime) runs intents and queries through the real system paths without UI automation; use it for integration tests, keep pure logic in unit tests. Usage: Apple's `app-intents-whats-new-27`, or the framework interface.
- Spotlight: type the short title; check the App Shortcut shows.
- Use `Logger` in `perform()` and Console.app to debug intents running outside the app process.
