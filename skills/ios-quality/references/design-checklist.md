# Design checklist (Liquid Glass; checked against iOS 27.2 SDK, Dec 2026)

Actionable UI rules distilled from the Design volume of "A Best-in-Class iOS App" (Jordan Morgan), rewritten and
updated past the book's iOS 15 cutoff. Process/philosophy chapters are omitted. **verify** = confirm against current
SDK/HIG before treating as a hard rule. Companion: `ux-patterns.md` (behavior, APIs).

Apple docs: [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines) ·
[HIG: Layout](https://developer.apple.com/design/human-interface-guidelines/layout) ·
[HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials) ·
[TN3192 (UIRequiresFullScreen)](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key)

## Contents
Navigation · Bars · Modality · Feedback and reinforcement · Color · Copy · Gestures · Device and iPad · Foldable iPhone (iPhone Duo) · App voice (5 lines)

Open only the section you need (search for its heading).

## Navigation
- DO pick structure from content: one main content type -> hierarchical (`NavigationStack` push/pop); several peer
  areas -> flat (`TabView`); immersive/game -> content-driven. Combining (a stack per tab) is normal.
- DO use stock navigation (`NavigationStack`, `NavigationSplitView`, `TabView`), because you get back-swipe, long-press
  back history, RTL mirroring and iOS 26 visuals for free. Never reimplement push/pop or the back button.
- DO give every pushed screen a meaningful title (names the screen, not the app), and always a way back or out.
- DO adapt by width, not device: compact -> `TabView`/stack, regular -> sidebar/split. `TabView` with
  `.tabViewStyle(.sidebarAdaptable)` (iOS 18+) does this for you.
- DON'T branch on `UIDevice.current.userInterfaceIdiom == .pad` for layout, because iPad Split View/Slide Over and
  window resizing give compact widths. Use `@Environment(\.horizontalSizeClass)` or available size. With the iOS 27
  SDK iPhone apps are resizable too (iPhone Mirroring on Mac, iPhone apps on iPad keep the phone idiom), so idiom,
  orientation and `UIScreen.main` are wrong inputs on iPhone as well.
- DO keep the selected row visible as a breadcrumb in split views and deselect it (animated with the pop) in stacks;
  `List(selection:)` and `UITableViewController` handle it. UIKit custom: deselect alongside
  `transitionCoordinator` and re-select if the interactive pop is cancelled.
- DON'T show a disclosure chevron on rows that present modally; chevron means push.
- DON'T use segmented controls or toolbars for navigation; segments filter the current content, toolbars hold actions.

## Bars
Navigation bar
- DO keep it to leading item(s), title, trailing item(s). Trailing = the screen's key actions (Add, Edit); about 3
  max in compact width, 4 in regular. Don't add leading items beside a back button.
- DO use `.toolbar` with semantic placements: `.confirmationAction` (Done/Save), `.cancellationAction` (Cancel),
  `.primaryAction`, `.topBarTrailing`, `.bottomBar`, `.keyboard`; the system positions them correctly per platform.
- DO keep item style consistent: icons (SF Symbols) or text, not a mix in one bar, unless the text is a confirm action
  (iOS 26 renders Done/confirm prominently). **verify** current HIG wording.
- DO use large titles on top-level, content-heavy screens; inline titles on detail screens.
- `navigationSubtitle` on iOS 26 for secondary context (e.g., "12 items"); iOS 26+.
- iOS 27: bars can minimize on scroll. SwiftUI `.toolbarMinimizationBehavior(.onScrollDown, for: …)` (replaces the
  pre-release `toolbarMinimizeBehavior` name), UIKit `navigationItem.navigationBarMinimization`. Bars can also be
  vertical on wide/foldable layouts; mark items with `.visibilityPriority(.high/.low)` so the important ones survive
  when space runs out, and don't assume a horizontal bar at the top.

Tab bar
- DO use it for top-level sections only, 5 or fewer tabs (more spills into a "More" list), each with SF Symbol + title.
- DO keep tabs stable: never remove, reorder or disable tabs at runtime; show an explanatory empty state instead.
- DO use badges sparingly, for actionable counts only.
- DON'T show a toolbar and tab bar at the same time on one screen (keyboard accessory toolbars excepted); push to a
  screen without the tab bar or move actions into the nav bar.
- iOS 26: the tab bar floats as Liquid Glass. `.tabBarMinimizeBehavior(.onScrollDown)` shrinks it while reading;
  `.tabViewBottomAccessory { }` adds a persistent accessory (e.g., now playing) above it. A `Tab(role: .search)` sits
  apart from the others. Use these instead of custom floating bars.
- iOS 27: UIKit `UITabBarController.prominentTabIdentifier` keeps one key tab visible when the bar collapses (no
  SwiftUI counterpart found in the 27.2 SDK). If tabs can be hidden, keep the selection on a visible tab: selecting a
  hidden one can crash with SDK 27.

Sidebar / split view
- DO offer a sidebar in regular width (iPad, large windows) for flat navigation; it can hold sections, user
  shortcuts and two levels. Keep the system sidebar toggle available.

Toolbar
- DO use for actions on the current content; in compact width at the bottom (`.bottomBar`), in regular width move them
  into the nav bar. iOS 26 groups toolbar items into glass capsules; use `ToolbarSpacer` (iOS 26) to separate groups
  rather than custom backgrounds.

Search
- DO use `.searchable`/`UISearchController`, never a custom text field styled as a search bar. iOS 26 places search
  in the bottom toolbar area on iPhone by default. Tokens for combinable filters; scope bar for ≤ 3 scopes.

Liquid Glass rules (iOS 26)
- DO let system bars, tab bars, toolbars and sheets render their own glass; recompile with the current (iOS 27) SDK and remove
  old customizations first.
- DON'T paint opaque/custom backgrounds behind bars (`.toolbarBackground(...)`, `UINavigationBarAppearance` with solid
  colors), because they fight the glass and scroll-edge effect. Keep content scrolling under bars; the system applies a
  scroll-edge effect for legibility (`.scrollEdgeEffectStyle(_:for:)`, iOS 26).
- DON'T put glass on content (rows, cards, images); glass is for the functional layer floating above content. Use
  `.glassEffect()` / `.buttonStyle(.glass)` / `.glassProminent` sparingly for custom floating controls (iOS 26).
- DO extend hero imagery under the sidebar/inspector with `.backgroundExtensionEffect()` (iOS 26).
- No opt-out: `UIDesignRequiresCompatibility` (the iOS 26 escape hatch) is ignored when you build with the iOS 27 SDK.
  Remove it and fix the UI. iOS 27 adds no new public glass API; recompiling picks up the refreshed materials.
- Test with Reduce Transparency and Increase Contrast; glass changes appearance under both.

Status bar
- DON'T hide it except in immersive media/games, and never fake your own. Content scrolling beneath it needs a bar or
  material behind it for legibility (system bars handle this).

## Modality
- Present modally only if the task is (1) focused and self-contained, (2) a different context from the current one,
  and (3) on iPad/regular width it can't reasonably be done inline. Otherwise push or edit inline.
- DO always provide an exit (Cancel/Done/Close), mandatory for `fullScreenCover`, where swipe-to-dismiss doesn't exist.
- DO protect unsaved edits: `.interactiveDismissDisabled(isDirty)` and a confirmation dialog on Cancel — on *every* editor
  in the app (progress, notes, quotes, add/edit forms, records), ideally through one shared close-button/guard component
  so new editors get it by default. Search the project for all `.sheet`/`.fullScreenCover` editors when fixing one.
- DO confirm state changes that silently destroy user data even when they don't look destructive — e.g. "Mark as
  finished" or "Did not finish" that resets a saved position, a status change that clears progress. Say what will be
  lost ("Your bookmark at page 214 will be cleared"), or make it undoable.
- DO label confirm buttons with the consequence, not a bare verb: "Close Without Saving", "End Reading" — not "Delete"
  or "OK". A short verb can read as something worse (in Turkish "Sil" sounds like deleting the whole item). Give
  irreversible choices the destructive role.
- DO route the same outcome through the same completion flow. If finishing from a menu and finishing from the main
  editor both end a task, both should reach the same result screen (rating, summary, share), so neither path silently
  skips steps.
- DON'T add a confirmation where nothing is lost. Confirm only when the action discards something the user can't get
  back: "Mark as finished" on an item with no saved progress, or Cancel on an untouched form, should just happen. A
  dialog on every tap teaches users to dismiss dialogs without reading, including the ones that matter. Decide per call
  site from the data (`progress > 0`, `isDirty`), not per action type.
- DO compute "dirty" against a baseline captured once: store the original values when the editor appears (in `@State`,
  set in `.onAppear`/`.task` only if still nil, or passed into the editor's `init`), never re-read from the live model
  (which may already hold the edits) or recomputed on every render. Compare like with like: if the save path trims or
  normalizes text, normalize both sides (`draft.trimmed != baseline.trimmed`), not trimmed draft against raw original,
  or a note that originally ended in a space reads as dirty forever. Unit-test it: untouched editor → not dirty; type
  and delete the same character → not dirty; whitespace-only change → matches what Save would store.
- DO use sheets with detents (`.medium`) for quick tools that benefit from visible context.
- System modals: `.alert` for urgent info/critical errors only; `.confirmationDialog` to confirm an action the user just
  started (anchored to its source on iPad); `ShareLink` for sharing; popovers for small, contextual content on iPad.
- DO prefer inline editing on iPad (rename in place) over modal forms.

## Feedback and reinforcement
- Confirmational: every custom tappable has a pressed state (use `ButtonStyle`, not `onTapGesture`, which also gives
  accessibility traits).
- Informational: status lives out of the way (toolbar caption "Updated just now"), never blocking interaction.
- Reversible: prefer undo (and Recently Deleted for permanent data) over confirmation; confirm only irreversible
  destructive actions, and name the action ("Delete 3 Photos").
- Tactile: haptics for meaningful outcomes (success, failure, snapping) via `.sensoryFeedback`, not every tap.
- DON'T confirm trivial successes ("Name saved!"); the visible result is the confirmation.
- DO persist user-entered drafts continuously so a crash or termination loses nothing.

## Color
- DO define text colors first: primary, secondary, tertiary via semantic styles (`.foregroundStyle(.primary/.secondary/
  .tertiary)`, `UIColor.label`, `.secondaryLabel`), then backgrounds (`systemBackground` / `systemGroupedBackground`
  and their secondary variants), then one tint.
- DO use few colors: one brand accent (AccentColor in the asset catalog, or `.tint()`) for interactive elements, system
  colors for status (red destructive, green success). Don't color non-interactive text with the tint.
- DO define custom colors in the asset catalog with Any/Dark and High Contrast variants (one name, four values);
  never names like `textDarkMode` or `colorScheme == .dark ? x : y` scattered in views.
- DO support Dark Mode from day one, and respect elevation (sheets/popovers use elevated backgrounds automatically
  when you use system background colors). Don't hardcode `.black`/`.white` surfaces.
- DO meet contrast: at least 4.5:1 for body text, 3:1 for large text (~18 pt regular / 14 pt bold and up) and
  essential UI glyphs (WCAG AA); 7:1 is the enhanced (AAA) target, nice but not required. Check with Accessibility
  Inspector's contrast calculator in light, dark and Increase Contrast.
- DON'T convey meaning by color alone; pair with an icon, label or shape (helps color-blind users and Color Filters).
- Forcing a scheme per screen (`.preferredColorScheme`) is cheap; a full custom theming system is expensive, decide early.

## Copy
- DO write for the user, not the programmer: no jargon, codes or raw `localizedDescription` dumps.
- DO label buttons with verbs; use verb + noun when context is ambiguous ("Delete Message", "Close 3 Tabs").
- DO make error messages specific and actionable: what happened + what to do next ("Couldn't save. You're offline;
  we'll retry when you reconnect.") Never blame the user; never be cute in errors.
- DO keep explanations to 1-2 sentences.
- DO use relative dates where natural ("Today", "Yesterday", `Text(date, style: .relative)`,
  `.formatted(.relative(presentation: .named))`); include time only when it matters; mind time zones.
- DO format numbers/currency/percent with `FormatStyle` (`.formatted(.currency(code:))`, `.percent`,
  `.number.notation(.compactName)` for "1.2K"), never string-built "$" + value.
- DO pluralize correctly via String Catalog plural variations; no "1 items".
- DO use consistent terminology across the app (pick "Delete" or "Remove", not both).

## Gestures
- DON'T make any action gesture-only; every swipe, long-press, shake or multi-finger action needs a visible
  alternative (button, menu item), because gestures are undiscoverable and harder for assistive tech.
- DO expose swipe-only row actions as accessibility custom actions too (swipe actions in `List` do this automatically;
  custom gestures need `.accessibilityAction(named:)`).
- DON'T override system/edge gestures (back swipe, Home, Control Center, Notification Center) outside games; use
  `.defersSystemGestures(on:)` only for immersive content.
- DO use standard meanings: tap select, long-press context menu, swipe row actions, pinch zoom, shake undo, drag to
  move/drop. Don't redefine them.
- Playful/novel interactions must be optional and duplicate a conventional path.

## Device and iPad
- DO respect safe areas (SwiftUI default; UIKit `safeAreaLayoutGuide`). Only backgrounds/media use
  `.ignoresSafeArea()`, never controls or text.
- DO lay out by size class/available width (`ViewThatFits`, `horizontalSizeClass`, `containerRelativeFrame`), not
  device model, because iPad windows are freely resizable in iPadOS 26.
- DON'T stretch the iPhone UI on iPad: use sidebars to flatten navigation, inspectors (`.inspector`, iOS 17+) instead
  of modal detail, inline editing, multi-column layouts, readable line widths for text.
- DO support iPad inputs: keyboard shortcuts, pointer hover, drag and drop, multiple windows/scenes where documents
  or items benefit.
- `UIRequiresFullScreen` no longer opts out of resizing once you build with SDK 27: the scene resizes *discretely*
  (snapping to sizes matching real screens) instead of freely. Support arbitrary sizes and drop the key (TN3192).
- iPadOS 27 hides symbol images on menu-bar items by default. Opt in only where the icon names an object rather than
  an action: SwiftUI `.labelStyle(.titleAndIcon)`, UIKit `UIMenuElement.preferredImageVisibility`.
- DO verify the compact-width iPad layout (narrow windows) and every Dynamic Type size, both orientations. Don't rely on locking orientation: with SDK 27 it is a preference that resizable environments may ignore.
- Image assets: vectors (PDF/SVG) or @2x/@3x; no blurry upscaled bitmaps.

## Foldable iPhone (iPhone Duo)
Checked against the iOS 27.2 SDK: the hinge APIs are `anyAppleOS 27.1` (iOS 27.1+); the simulator device type is
"iPhone Duo". Layout rules from the sections above still apply; these are the extra checks.
- DO treat folded and unfolded as two size classes of the same scene, not two devices: the app keeps running and
  resizes when the user opens or closes it. Keep state (scroll position, selection, drafts) across the change.
- DO keep text, controls and focal content out of the division area. SwiftUI: `GeometryProxy.reservedRegions(kind:
  .division)` (and `.occlusion` for areas covered by hardware); UIKit: `UIView.reservedRegions(kind:)`. Each region has a
  `frame`, `margins` and `isActive`; split two-pane layouts at the division instead of running a column across it.
- DO react to posture only for features that benefit (a video player or camera in tabletop, half-open): SwiftUI
  `.onHingeChange { old, new in new.hinge?.status == .partiallyOpen }` (`DeviceHinge.Status`: `.closed`,
  `.partiallyOpen`, `.fullyOpen`; plus `angle`); UIKit `UIHingeInteraction`. `hinge` is nil on devices without one.
  Never make a task depend on posture.
- DO expect vertical bars on wide layouts (`EnvironmentValues.toolbarVerticalEdge`, UIKit
  `traitCollection.verticalBarEdge`) and give toolbar items `visibilityPriority`, as in the Bars section.
- DON'T branch on a device model or screen size to detect the foldable; read size class, container size and reserved
  regions, so the same code handles iPad windows and iPhone Mirroring.
- Test: boot an "iPhone Duo" simulator; check folded, half-open and open, rotate in each, fold and unfold mid-task
  (editing a draft, playing media, a sheet presented), and the largest Dynamic Type size in the folded state. Xcode 27.2's
  device tooling can drive the posture (see `whats-new-ios27.md`; **verify** where the control lives in your Xcode).
  Treat simulator results as layout evidence only; hinge timing and feel need the hardware.

## App voice (5 lines)
1. Pick one tone (calm, friendly, playful...) from audience and purpose; write it down.
2. Apply it everywhere: copy, color, type, corner radii, motion, icons.
3. Never mix tones (no jokes in error dialogs or destructive confirmations).
4. Playful only in low-stakes places (empty states, celebrations), never at the cost of clarity.
5. Website, App Store text and notifications use the same voice.
