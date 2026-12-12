# Verification status

Last verified 2026-12-05 on one Mac with Xcode 27.2 (`27B52`), iOS 27.2 Simulator runtime (`24B8117`). The results below were run locally unless marked as hosted CI. No physical-device results are reported here.

## What was run

| Command | Result |
| --- | --- |
| `./Checks/verify.sh` (no UDID) | Passed: skill bundle check + smoke install + ZIP, 5 eval cases, legacy-API scan (0 hits), `LabCoreTests` 12 tests / 0 failures (macOS), `** BUILD SUCCEEDED **` for iOS Simulator, built-product checks. |
| `./Checks/verify.sh <dedicated simulator UDID>`, run 1 | Passed: `LabCoreTests` 12 / 0 failures; `LabUITests` 14 / 0 failures (332.9 s); `** TEST SUCCEEDED **`; built-product checks OK. |
| Same command, run 2 | Passed: 12 / 0 core, 14 / 0 UI (332.4 s). |
| Same command, run 3 | Passed: 12 / 0 core, 14 / 0 UI (331.2 s). |
| `./Checks/capture.sh <UDID>`, runs 3 and 4 (final code) | Each passed: `VisualCaptureTests` 3 / 0 failures in the light run and 3 / 0 in the dark run (about 465 s each), 24 PNGs, and `manifest.json`. `python3 -I Checks/capture-compare.py` found **24 / 24 byte-identical** between the two runs. |
| `./Checks/capture.sh <UDID>`, runs 1 and 2 (fixed 2 s wait) | 21 / 24 byte-identical. The 3 that differed were light AX XXXL captures after a scroll, where the home indicator was caught mid-fade (6,452 px in one 432×15 px strip). Fixed by waiting until the screen is stable; run 3 matched run 2 exactly. |
| `./Checks/verify.sh` (no UDID), after adding the capture pipeline | Passed (same checks as above; `** BUILD SUCCEEDED **`). |
| `./Checks/verify.sh <IQS-Visual UDID>`, after adding the capture pipeline | Passed: 12 / 0 core; `LabUITests` 14 / 0 (334.0 s); `VisualCaptureTests` 3 skipped as designed; `** TEST SUCCEEDED **`. |

The visual-capture runs used a dedicated `IQS-Visual` simulator (iPhone 17 Pro, iOS 27.2), which was deleted afterward. The images and result bundles were kept outside the repository and are not published; run `./Checks/capture.sh` to regenerate them. Without `LUMO_CAPTURE_APPEARANCE`, `VisualCaptureTests` skips itself, so `verify.sh <UDID>` reports its 3 tests as skipped.

The three UI runs were consecutive, used the same repository state, and had no retries or skipped tests. The simulator was a dedicated `IQS-Lab` device (iPhone 17 Pro, iOS 27.2) made for this verification and deleted afterward. Result bundles (`verify-ui-run{1,2,3}.xcresult`) and logs were kept outside the repository in `../ios-quality-skills-artifacts/`.

App, widget and UI-test targets build in Swift 6 language mode (`SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`) with no compiler warnings. `LabCore` as a Swift package still uses tools version 5.9.

## What the checks cover

| Area | Evidence | Boundary |
| --- | --- | --- |
| Agent Skill bundle | `install-skill.sh --check-only`, `--target dir`, `--zip` | Discovery by external AI clients (Claude Code, Codex, Gemini CLI, Copilot CLI, Claude.ai) was not tested. |
| Core logic (`LabCoreTests`, 12) | Search race, Undo neighbor identity + Redo clearing, DST recurrence, archive duplicate labels + corrupt JSON, per-slot storefront audit, form-error focus state, `RouteResolver` parsing/deduplication, `VoiceControlNames` input-label order. | Deterministic fixtures only. |
| Built product | `plutil`/bundle checks: embedded `LabWidget.appex` (`com.apple.widgetkit-extension`), `lumolab` URL scheme, compiled `en.lproj` + `ar.lproj` strings. | No widget gallery, signing or entitlement behavior. |
| UI tests (`LabUITests`, 14) | Broken vs Repaired for search, button undo/redo, **⌘Z / ⌘⇧Z through the system `UndoManager`** (Broken does nothing), archive, listing, form error, adaptive layout, UIKit toggle label/value/visible title, Arabic catalog entry, split-view sheet cancel; variant switch resets demo state; `lumolab://recipe/archive?variant=repaired` delivered by `XCUIDevice.shared.system.open(_:)` cold (app terminated) and warm (app in the foreground on another recipe, URL sent twice); Back then lands on the recipe list. | Shake and three-finger undo share the `UndoManager` path but were not driven. "Warm" means the app was in the foreground before delivery; XCUITest does not expose a PID to prove the same process. `accessibilityUserInputLabels` cannot be read through XCUITest, so it is unit-tested via `VoiceControlNames`. |
| Visual evidence (`capture.sh`, 24 PNGs) | Broken vs Repaired screenshots for `adaptive`, `localization` and `navigation`, in light and dark (`simctl ui appearance`), at the default size and at AX XXXL (`-UIPreferredContentSizeCategoryName`, the real system size). The status bar is fixed at 9:41. Each was checked by eye: all 12 Broken/Repaired pairs show the difference (see `manifest.json` findings). | One iPhone simulator in portrait, end state only. Shows nothing about VoiceOver speech or order, focus moves, hit areas, animation smoothness or haptics. [RECIPES.md](RECIPES.md#visual-evidence) lists the separate evidence for each. `-UIUserInterfaceStyle Dark` as a launch argument had no effect on iOS 27.2. |
| Accessibility audit | `performAccessibilityAudit()` (all audit types) on the Repaired screen of all 10 recipes. Three issue kinds are ignored, each documented in `LabUITests.isKnownAuditFalsePositive`: contrast on disabled controls, contrast "nearly passed" (system tint and section headers at 3:1 or more), and Dynamic Type "partially unsupported" on SwiftUI Form rows. The last is backed by `testFormRowsGrowWithSystemTextSize`. All other issues fail the test. | Default screen state only: not results after interaction, not the full-screen navigation lab. The audit does not replace VoiceOver, Voice Control or Switch Control on hardware. |

## Not run

- Physical iPhone/iPad: VoiceOver speech and order, Voice Control and Switch Control, Shake to undo, iPad split rotation and hardware keyboard.
- Home Screen widget gallery and widget tap, in-place upgrade over a previously installed build, signed builds.
- Live App Store storefront checks.
- **Hosted CI baseline:** [Verify run #11 (2026-12-12)](https://github.com/bylumoworks/ios-quality-skills/actions/runs/49022861676) passed for `c91d8bd` on Xcode 26.6 (`17F113`), the runner fallback. The job log confirms skill smoke install and ZIP, eval checks (37/37 routing fixtures), 12 Swift package core tests with no failures, a generic iOS Simulator build, and built-product checks. No simulator UDID was passed: no simulator UI tests ran. This is separate from the local Xcode 27.2 results above.
- Installing or using the skill in external clients.

The chapter map ([SOURCE-MAP.md](SOURCE-MAP.md)) covers the source structurally; a mapped chapter is not an implemented case. The source companion targets were inventoried only, not built or signed.
