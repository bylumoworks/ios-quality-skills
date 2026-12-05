# Reproducible recipes

Every recipe identifies the observable promise, a sequence, the repair, and its evidence boundary. Switching the Broken/Repaired picker resets the demo's state, so one run never leaks into the other.

| ID | How to reproduce | Expected after the repair | Evidence boundary |
| --- | --- | --- | --- |
| search | Start Oak and Orion. Complete Orion, then Oak. | Orion remains visible. Apply a generation guard even if the old network task does not respect cancellation. | Deterministic order injection is not a production latency benchmark. |
| undo | Delete Oak #3. Insert a row at top. Undo (button, ⌘Z, Shake or three-finger swipe), then Redo (⌘⇧Z). | The deletion is registered with the scene's `UndoManager` (Redo registered while undoing). The original ID returns between Lake #2 and Hill #4 exactly once, and Redo reapplies the deletion until a new edit clears the Redo stack. | UI tests drive ⌘Z/⌘⇧Z through the system `UndoManager`; Shake and three-finger gestures share that path but are not driven by XCUITest. Both-neighbors-missing and concurrent sync edits need a product policy. |
| time | Compare the March 2 → March 9 fixture for New York. | 09:00 stays 09:00 despite the changed UTC offset. | A 09:00 fixture does not decide what to do with a skipped or doubled 02:00 time. |
| archive | Migrate in each mode. Both rows are named Oak; the broken importer keys by display text, so one is dropped. | IDs a and b survive and new fields receive defaults; malformed input throws in the core test. | Before using in production, upgrade a copied v1 install in place and verify interrupted writes. This demo is in memory. |
| listing | Compare both checkers against the same inputs: medium r2, large r1; both must be r2. | Large r1 is reported even though medium is current. Missing or conflicting data is not a match. | Both input and result are synthetic. Verify the live storefront and preview on each relevant device class. |
| focus | Activate Save twice with an empty title, then enter a title and save again. Repeat on hardware with VoiceOver enabled. | Every invalid submit requests deferred focus onto the mounted error; a valid save clears the error cleanly. | Unit/UI tests and `performAccessibilityAudit` verify state and visibility; spoken VoiceOver cadence requires hardware. |
| adaptive | Enable accessibility text in the lab, try Details in each implementation. Repeat with system accessibility sizing and a narrow iPad window. | Text wraps as needed and Details stays reachable without shrinking type size. With the preview off, the demo follows the system text size instead of pinning one. | The in-app switch is a preview; test system settings and real device layouts separately. |
| toggle | Inspect and activate the UIKit mute control twice in each mode, then repeat with VoiceOver and Voice Control on hardware. | `accessibilityLabel` stays stable ("Mute sample sounds"), `accessibilityValue` toggles Off/On, and `accessibilityUserInputLabels` lists the visible title first ("Mute sample"/"Unmute sample") plus the label, so Voice Control users can say what they see. | XCUITest cannot read `accessibilityUserInputLabels`; the names come from `VoiceControlNames` (unit-tested) and the UI test checks label, value and visible title. Real VoiceOver speech, Voice Control and Switch Control need hardware. |
| localization | Enable Preview Arabic, then compare the same card in both modes. | Curated text uses the compiled Arabic String Catalog entry, currency uses `ar_SA` (spoken with the full currency name), directional icons mirror, and layout follows RTL. | One card is not whole-app localization; the rest of the app's UI copy is English-only in the String Catalog. Verify pluralized messages and independent locale/language changes in the host product. |
| navigation | Choose River route, open Inspect route, then Cancel. Repeat in narrow and wide windows. | The same route remains selected and visible. Cancelling is not navigation reset. | Verify rotation, split-width restoration, and keyboard focus separately. |
| widget | Open `lumolab://recipe/archive?variant=repaired` from a terminated app and from a warm app on another recipe; also add Lumo Lab Route from the Home Screen widget picker. | Both cold and warm paths open the archive recipe once, without stacking duplicates (Back lands on the recipe list), and query parameter order does not matter. | UI tests deliver the URL through `XCUIDevice.shared.system.open(_:)` cold and warm; "warm" means the app was in the foreground before delivery (XCUITest does not expose the process ID). Embedded `.appex`, `plutil` and `RouteResolver` tests do not replace an actual Home Screen gallery tap. See [verification guide](../skills/ios-quality/references/verification.md). |

## Is the Broken behavior a real-world pattern or simulated?

"Real-world" means the Broken code path is the defect itself, written the way it commonly appears in apps. "Simulated" means the Broken path is a deliberate stand-in that produces the symptom without reproducing the usual root cause.

| ID | Broken behavior | Kind | Note |
| --- | --- | --- | --- |
| search | Any finishing request overwrites the result (no generation guard). | Real-world | The response order is injected by buttons instead of a network. |
| undo | Reinserts at the stale index and never registers with `UndoManager`, so ⌘Z/Shake do nothing. | Real-world | Index-based undo tickets and screen-local undo buttons are both common. |
| time | Adds 604,800 seconds instead of 7 calendar days. | Real-world | — |
| archive | Importer keys records by display text, dropping duplicates. | Real-world | The v1 fixture is an in-memory JSON sample. |
| listing | Checker compares only the first expected slot (`prefix(1)`). | Simulated | Stands in for spot-checking one device class; real tools fail in less explicit ways. |
| focus | Never requests VoiceOver focus for the error. | Real-world | — |
| adaptive | Single-line title in a fixed 38 pt clipped row. | Real-world | — |
| toggle | Generic label ("Sound control"), no value, no input labels. | Real-world | — |
| localization | Ignores the Arabic preview switch entirely. | Simulated | Stands in for hard-coded strings/formatters; the switch is a lab-only preview, not a system language change. |
| navigation | `onDismiss` explicitly sets the selection to nil. | Simulated | Real apps usually lose selection through state owned by a rebuilt view or an over-eager reset; here it is cleared on purpose. |
| widget | `RouteResolver.apply(variant: .broken)` appends a duplicate destination. | Simulated in core only | The app always uses the repaired router; the Broken router is exercised by `LabCoreTests`, not by the UI. |

Propose tests for the seam that could regress, not simply screenshots of the good path.

## Visual evidence

```sh
./Checks/capture.sh <sim-UDID> [output-dir]   # default: ../ios-quality-skills-artifacts/visual/
python3 -I Checks/capture-compare.py <run-a-dir> <run-b-dir>   # determinism check between two runs
```

`capture.sh` sets the simulator's status bar to a fixed state (9:41, full battery, full signal), runs only `VisualCaptureTests` (it is skipped by `verify.sh <UDID>`), and saves 24 PNGs named `<recipe>-<variant>-<appearance>-<size>.png`. They cover `adaptive`, `localization` and `navigation` in Broken and Repaired, light and dark, at the default size (Large) and at accessibility XXXL. It also writes `VisualCapture-{light,dark}.xcresult` and `manifest.json`. For each PNG the manifest records the recipe, variant, appearance, text size, device, OS, Xcode, the `LumoLabApp.swift:<line>` of the view that renders it, and what Broken shows wrong compared with Repaired. Both settings come from outside the app. Appearance is set with `xcrun simctl ui <UDID> appearance` before each of two runs, because iOS 27.2 ignores the `-UIUserInterfaceStyle` launch argument. Text size is set per launch with `-UIPreferredContentSizeCategoryName`, so `adaptive` uses the real system size while its in-app preview toggle stays off. Every image comes from a fresh launch.

Two consecutive runs gave 24 of 24 byte-identical PNGs. An earlier version waited a fixed 2 s and differed in 3 of 24 images, all light at AX XXXL after a scroll: the home indicator was caught mid-fade. Captures now wait until the screen stops changing. A run takes about 16 minutes. `capture-compare.py` reports byte-identical files, and for any that differ it gives the changed pixel count and region.

**What the images prove:** what each variant *looks like* after the recipe's steps on one iPhone 17 Pro simulator in portrait. At AX XXXL, Broken `adaptive` cuts the title and the Details label down to one 38 pt row. Broken `localization` stays English and left-to-right while Preview Arabic is on. Broken `navigation` returns to an empty Routes list after Cancel. In each case Repaired shows the full layout, the Arabic right-to-left card, or the kept selection, in both appearances.

**What they do not prove, and where that evidence comes from:**

| Not shown by a screenshot | Separate evidence |
| --- | --- |
| VoiceOver speech and reading order | Labels and values: `LabUITests` (`testUIKitControlExposesStableLabelAndTogglingValue`, the `locale-currency` full-name label) and `performAccessibilityAudit`. Spoken output and order: VoiceOver on hardware (not run; see [STATUS](STATUS.md)). |
| Focus moves | `testFormErrorRetriesAndClearsAfterCorrection` and the `FormValidation` unit tests check that focus is *requested*. Whether VoiceOver actually lands on the error needs hardware. |
| Tap target size and hit-testing beyond what is visible | The hit-region checks of `performAccessibilityAudit` on every Repaired screen, plus `testAdaptiveLayoutKeepsDetailsActionReachable`, which taps Details. A visible button can still be too small or covered. |
| Animation smoothness | Not covered by this lab. Use Instruments (Animation Hitches) on a device. Each capture waits until the screen has stopped changing, so it shows only the end state. |
| Haptics | Not covered. The lab plays no haptics, and the simulator cannot produce them. Use a physical device. |
| Other devices, iPad split widths, rotation, Increase Contrast, other languages | Not captured. These are single-device portrait images. |
