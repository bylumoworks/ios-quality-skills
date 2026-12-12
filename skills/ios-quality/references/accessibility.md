# Accessibility (checked against iOS 27.2 SDK, Dec 2026 / Swift 6, SwiftUI-first)

Treat accessibility as part of "done" for every screen. The goal is not to tick audit boxes: a VoiceOver, Voice Control, Switch Control or large-text user should be able to finish every task a sighted touch user can. Stock SwiftUI/UIKit controls do most of the work. Most bugs come from custom views, gestures, fixed sizes and visual-only meaning.

Apple docs: [HIG: Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility) · [Accessibility framework](https://developer.apple.com/documentation/accessibility) · [HIG: VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover) · [XCTest](https://developer.apple.com/documentation/xctest)

Start with the review checklist; open other sections only when a checklist item or the task points there (search for the heading).

## Table of contents
1. Review checklist
2. VoiceOver basics: label, value, hint, traits
3. Grouping, flattening, order
4. Custom and system actions
5. Rotors
6. Focus and notifications
7. Dynamic Type and text
8. Motion, transparency, contrast, color preferences
9. Voice Control and Switch Control
10. Custom content and speech control
11. Images, charts, custom drawing
12. Other settings and rare APIs
13. Testing workflow (Inspector, overrides, audits, device passes)

---

## 1. Review checklist

Run this against a screen. Every item should be checkable from the code or one pass with a tool.

**VoiceOver semantics**
- [ ] Every icon-only `Button`/`Image` that does something has an `accessibilityLabel` (short noun or verb, no "button", no value).
- [ ] Decorative images are hidden (`Image(decorative:)` or `.accessibilityHidden(true)`).
- [ ] No `onTapGesture` on a plain view without the `.isButton` trait. Use a real `Button` instead.
- [ ] Section titles have `.isHeader` (or `.accessibilityHeading`), so the Headings rotor works.
- [ ] Changing values (sliders, steppers, toggles, progress, ratings) expose `accessibilityValue`, and custom ones support increment/decrement (`.accessibilityAdjustableAction`).
- [ ] Hints only where the result of activating is not obvious. They are never merged into the label.
- [ ] All label/value/hint strings are localized.

**Structure**
- [ ] Group related text without swallowing frequent or stateful controls (favorite, play, checkbox).
- [ ] Restore hidden secondary actions once. For an intentional single stop, preserve state and a visible action path (section 3).
- [ ] Reading order matches visual meaning. Use `accessibilitySortPriority` / `.contain` only where needed.
- [ ] Custom tab bars have `.isTabBar`. Custom sheets/popups support the escape gesture and have a visible close button.
- [ ] Swipe-only, long-press-only or drag-only features have an accessible alternative (an action or a button). This includes iOS 27 `reorderable()` drag reordering and `swipeActionsContainer()` rows outside `List`: add "Move Up/Down" custom actions.

**Feedback**
- [ ] Transient results (saved, sent, error, loading done) are announced, or focus moves to them.
- [ ] Time-based events the user waits for (a timer or countdown ending, a download finishing) are announced, not only signalled by a haptic or a title change.
- [ ] After a big context change (new step, error banner, content swap) VoiceOver focus lands somewhere sensible.

**Dynamic Type**
- [ ] No fixed font sizes: semantic text styles, or `.custom(_:size:relativeTo:)`, or `UIFontMetrics`.
- [ ] Icon sizes, padding and custom heights that sit next to text scale with `@ScaledMetric`.
- [ ] Text never truncates at AX sizes on essential content: no `lineLimit(1)` on body copy, and UIKit labels use `numberOfLines = 0`.
- [ ] Horizontal rows switch to vertical at accessibility sizes. Long content sits in a `ScrollView`.
- [ ] Any `dynamicTypeSize` cap is justified and generous (cap at `.accessibility2`/`3` at the lowest, never at `.large`).
- [ ] Bars and controls that cannot grow offer the Large Content Viewer. Navigation-bar and toolbar items staying a fixed size at accessibility sizes is the system convention, not a defect; don't scale them.
- [ ] Layouts that switch at accessibility sizes (a toolbar button moved into the content, `ViewThatFits`) are re-checked for contrast and reachability: a `.borderedProminent` button on a light custom tint renders a white label (fix with an explicit dark `foregroundStyle`), and a pinned bottom bar can cover the content it relates to. Verify with a screenshot at AX5 and `performAccessibilityAudit(for: .contrast)`.

**Preferences**
- [ ] Reduce Motion: no essential info carried only by animation, and large or parallax or auto-playing motion is swapped for a fade or nothing.
- [ ] Reduce Transparency: custom blurs/materials get an opaque fallback.
- [ ] Differentiate Without Color: status shown by color also has a shape, icon or text.
- [ ] Increase Contrast: custom colors have high-contrast variants (asset catalog "High Contrast" or `colorSchemeContrast`).
- [ ] Text contrast is at least 4.5:1 (3:1 for large text) in light and dark modes.
- [ ] Animated images/GIFs respect the "Animated Images" setting where the API is available.
- [ ] Photos and video ignore Smart Invert (`accessibilityIgnoresInvertColors`).

**Input and targets**
- [ ] Hit targets are at least 44x44 pt (`.contentShape` or padding, not just the glyph).
- [ ] Controls with long or unpronounceable labels have short `accessibilityInputLabels` for Voice Control.
- [ ] Destructive actions have confirmation and no tight timeouts, which matters for Switch Control users.

**Verification**
- [ ] A UI test calls `performAccessibilityAudit()` on this screen (iOS 17+).
- [ ] One manual VoiceOver pass on device with Screen Curtain, and one pass at the largest AX text size.

---

## 2. VoiceOver basics: label, value, hint, traits

VoiceOver reads the **label, value, traits, then hint**, in that order, after a pause. Keep each piece in its own slot.

DO
- Make the label say *what it is*: "Favorite", "Share", "Profile photo". Put the role in a trait, not in the words ("Favorite button" is read as "Favorite button, button").
- Put state in the value: "3 of 5 stars", "On", "42 percent".
- Make the hint say *what happens*, and only when that is non-obvious: "Opens the order history".
- Prefer the real control (`Button`, `Toggle`, `Slider`, `Link`, `Menu`), which brings traits, actions and focus behavior for free.
- Add or remove traits, never overwrite them wholesale. In UIKit use `accessibilityTraits.insert(.button)`, because traits are an option set.
- Use `.isSelected` for the current segment or tab, and `.updatesFrequently` for timers and meters. In UIKit `isEnabled = false` gives "dimmed". In SwiftUI use `.disabled`.

DON'T
- Concatenate label, value and hint into one label string.
- Label with the asset name ("ic_heart_filled") or with visual description where function matters ("Heart" vs "Favorite").
- Overuse hints. Experienced users switch them off, so the label must stand alone.
- Rewrite a toggle's label to carry its state ("Sound on" / "Sound off", "Muted" / "Not muted"). Keep the label fixed on what the control affects ("Mute sound") and report the state in the value ("On" / "Off"). A label that flips breaks Voice Control commands, confuses users who learned the name, and makes UI-test queries flaky. The same applies to `accessibilityIdentifier`: keep it constant and unlocalized so tests can find the element in every state and language.

```swift
Button { toggleFavorite() } label: {
    Image(systemName: isFavorite ? "heart.fill" : "heart")
}
.accessibilityLabel("Favorite")
.accessibilityValue(isFavorite ? "On" : "Off")   // or add .isToggle trait (iOS 17+) and let iOS say it

Text("Recent orders")
    .font(.headline)
    .accessibilityAddTraits(.isHeader)            // or .accessibilityHeading(.h2)
```

- Conditional labels: `.accessibilityLabel(text, isEnabled: condition)` (iOS 18+) applies the label only when the condition holds.
- Do not use the deprecated `.accessibility(label:)`, `.accessibility(hint:)` and similar forms. Use the dedicated modifiers.

**UIKit:** set `isAccessibilityElement = true` on `UIImageView` or custom-drawn views that convey meaning or are interactive (they default to `false`), plus `accessibilityLabel` and `accessibilityTraits`. A tappable image also needs `isUserInteractionEnabled = true`. For non-view things (regions in a drawn view) create `UIAccessibilityElement(accessibilityContainer:)`, set `accessibilityFrameInContainerSpace`, and assign them to `accessibilityElements`. iOS 17 adds closure-based getters (`accessibilityLabelBlock`, `accessibilityValueBlock`, and others) that are evaluated lazily, which suits values that change often.

---

## 3. Grouping, flattening, order

A row with a title, subtitle, rating and badge should usually be **one stop**, not four. Flatten it, then re-expose any lost interactivity.

| Modifier | Effect | Use for |
|---|---|---|
| `.accessibilityElement(children: .combine)` | One element. Child labels are joined, and child `Button`s become custom actions | Quick flatten of simple rows |
| `.accessibilityElement(children: .ignore)` | One element, children invisible, *you* supply the label, value and traits | Rows where the combined text reads badly |
| `.accessibilityElement(children: .contain)` | Keeps children, marks a container for ordered traversal and the Containers rotor | Toolbars, cards with several real controls |
| `.accessibilityHidden(true)` | Removes from the tree | Decorative or redundant visuals |
| `.accessibilitySortPriority(n)` | Higher is read first within its container | Fixing order in ZStacks or overlays |
| `.accessibilityRepresentation { ... }` | VoiceOver sees the stand-in view's semantics | Custom controls that behave like a stock `Toggle`, `Slider` or `Button` |

DO
- Compose labels in natural speech order: "Blue Bottle, 4.5 stars, 1.2 miles, open now".
- Use `.ignore` plus an explicit label when `.combine` produces awkward punctuation or duplicate words.
- Mind inline controls when flattening. `.combine` / `.ignore` on a row that contains a real button (favorite heart, play, checkbox) turns it into a custom action at best: VoiceOver users find it only via the Actions rotor, the button's own state (selected/value) is no longer announced, and Voice Control users can't say its visible name to tap it (verify on device for your layout). For a control people use often, combine only the text part and leave the button as its own element:
  ```swift
  HStack {
      VStack(alignment: .leading) { Text(recipe.title); Text(cookTime) }
          .accessibilityElement(children: .combine)        // one stop for the text
      Spacer()
      Button(recipe.isFavorite ? "Remove from Favorites" : "Add to Favorites",
             systemImage: recipe.isFavorite ? "heart.fill" : "heart") { toggleFavorite() }
          .labelStyle(.iconOnly)
          .accessibilityAddTraits(recipe.isFavorite ? .isSelected : [])
  }
  ```
  If the row must be a single stop, expose the control as `.accessibilityAction(named:)` with a state-reflecting name *and* keep a visible path to it (context menu, swipe action) for Voice Control.
- Don't duplicate actions. `List` + `.onDelete` already gives VoiceOver a Delete action; adding a custom "Delete" action on the same row produces two.
- Use `.accessibilityRepresentation` for custom toggles and sliders, so they inherit the stock control's traits and adjustable behavior.
- Keep modal content modal. Custom overlays must stop VoiceOver from reaching views underneath: in SwiftUI present with `.sheet`, `.fullScreenCover` or `.alert` where possible, and in UIKit set `accessibilityViewIsModal = true` on the overlay.

DON'T
- Flatten a container that holds several independent primary controls (e.g. a toolbar). Use `.contain`.
- Leave interactive children unreachable after `.ignore`. Each needs a custom action (section 4).
- Hide information that only exists visually (e.g. a "Sold out" badge) when flattening. Put it into the label or value.

```swift
HStack { /* thumbnail, name, rating stars, distance, heart button */ }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(shop.name), \(shop.rating, format: .number) stars, \(shop.distanceText)")
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(named: shop.isFavorite ? "Remove favorite" : "Add favorite") { toggleFavorite(shop) }
```

**UIKit:** set child labels' `isAccessibilityElement = false`, and give the cell one `accessibilityLabel` and `accessibilityCustomActions`. Use `shouldGroupAccessibilityChildren = true` to keep VoiceOver inside a visual group before it moves on, and `accessibilityElements = [...]` for an explicit order.

---

## 4. Custom and system actions

Custom actions appear in VoiceOver's Actions rotor, in Voice Control ("Show actions"), and in Switch Control menus. They are the standard fix for swipe actions, context-only features and flattened rows.

DO
- Add an action for every swipe, long-press, drag or hover-only feature.
- Keep the action body a call to the existing method. Do not duplicate logic.
- Rely on the system for `List` `.swipeActions` and `.contextMenu`, which are exposed automatically. Verify each custom gesture.
- Implement **system actions** where they apply:
  - **Activate** (double-tap): for a view whose tap target differs from its center, or a gesture-only control. SwiftUI: `.accessibilityAction { ... }` (the default kind). UIKit: override `accessibilityActivate() -> Bool`.
  - **Adjustable** (swipe up/down): SwiftUI `.accessibilityAdjustableAction { direction in }` (it adds the adjustable trait). UIKit: the `.adjustable` trait plus `accessibilityIncrement()` / `accessibilityDecrement()`.
  - **Escape** (two-finger scrub, a "Z" shape): dismisses custom popups and sheets. SwiftUI: `.accessibilityAction(.escape) { dismiss() }`. UIKit: override `accessibilityPerformEscape() -> Bool`. (System sheets, alerts and navigation pop already handle it.)
  - **Magic Tap** (two-finger double-tap): the one primary action of the screen (play/pause, answer, send). SwiftUI: `.accessibilityAction(.magicTap) { }`. UIKit: `accessibilityPerformMagicTap()`.
  - **Scroll** (three-finger swipe) for custom paging containers: SwiftUI `.accessibilityScrollAction { edge in }`. UIKit: `accessibilityScroll(_:) -> Bool`, then post `.pageScrolled` with a "Page 3 of 7" string.
- In UIKit, return `false` from these overrides when nothing happened (end of range, nothing to dismiss), so VoiceOver can play its boundary sound.
- Give UIKit custom actions an `image:` (SF Symbol), which Switch Control shows in its menu.

DON'T
- Bury destructive actions as the only path. Name them clearly ("Delete message").
- Create more than a handful of actions per element. Order them by frequency.

```swift
MessageRow(message)
    .accessibilityAction(named: "Reply") { reply(message) }
    .accessibilityAction(named: "Archive") { archive(message) }
// iOS 16+: group several with .accessibilityActions { Button("Reply") { ... }; Button("Archive") { ... } }
```

UIKit: `view.accessibilityCustomActions = [UIAccessibilityCustomAction(name: "Archive", image: UIImage(systemName: "archivebox")) { _ in self.archive(); return true }]`.

---

## 5. Rotors

The rotor lets VoiceOver users jump between items of one kind. The system already provides Headings, Links, Containers and others if your **traits are right**. Add custom rotors for domain jumps: "Unread", "Errors", "Flagged", "Comments".

DO
- First fix traits (`.isHeader`, `.isLink`). That alone powers the built-in rotors.
- Add custom rotors for long lists or documents where users hunt for a subset.
- In SwiftUI, entries must refer to views in the same hierarchy (matched by `id` within a `ForEach`, or by `accessibilityRotorEntry(id:in:)` with a `@Namespace`). For lazy or offscreen content, the rotor entry can take a `prepare` closure that scrolls the target into view (with `ScrollViewReader`): `AccessibilityRotorEntry(_:id:in:prepare:)`.
- Use `.accessibilityRotor(_:textRanges:)` to jump between ranges inside a long `Text` (e.g. misspellings, mentions).

DON'T
- Point rotor results at static-text-only elements in UIKit without giving them a navigable trait. The rotor then appears but does nothing.
- Get next/previous wrong. In UIKit check `predicate.searchDirection`: `.next` means the item *after* `predicate.currentItem`, and `.previous` the one before. Return `nil` at either end, and test both directions.

```swift
List(messages) { MessageRow($0) }
    .accessibilityRotor("Unread") {
        ForEach(messages.filter(\.isUnread)) { m in
            AccessibilityRotorEntry(m.subject, id: m.id)
        }
    }
// Short form: .accessibilityRotor("Unread", entries: unread, entryLabel: \.subject)
```

- A rotor attached to a plain `VStack` may not find its entries. Attach it to a `List`, a `ScrollView` or a view with `.accessibilityElement(children: .contain)`.
- UIKit: `view.accessibilityCustomRotors = [UIAccessibilityCustomRotor(name:) { predicate in ... }]` returning `UIAccessibilityCustomRotorItemResult(targetElement:targetRange:)`.

---

## 6. Focus and notifications

DO
- **Announce** short-lived results that have no visible focus target (iOS 17+):
  ```swift
  AccessibilityNotification.Announcement("Draft saved").post()
  ```
  For urgency, set priority on an attributed string: `var s = AttributedString("Connection lost"); s.accessibilitySpeechAnnouncementPriority = .high` (iOS 17+), then post `Announcement(s)`.
- **Move focus** with `@AccessibilityFocusState` when new content appears (inline error, next form step, search results):
  ```swift
  enum Field: Hashable { case email, error }
  @AccessibilityFocusState private var axFocus: Field?

  TextField("Email", text: $email).accessibilityFocused($axFocus, equals: .email)
  if let error { Text(error).accessibilityFocused($axFocus, equals: .error) }

  .onChange(of: error) { _, newValue in if newValue != nil { axFocus = .error } }
  ```
  On first appear, setting focus right away can lose to the system's own focus placement. A short `Task { try? await Task.sleep(for: .milliseconds(300)); axFocus = ... }` is a pragmatic workaround (verify per OS).
- **Focus a view you just inserted only after it exists.** Assigning focus in the same update that adds an `if let error { … }` view can be silently dropped, because the target is not in the accessibility tree yet. Let the view mount first (yield one main-actor turn), and drive the request from a per-submit counter rather than from the message: when the user submits the same invalid form twice, the error text does not change, `onChange(of: error)` never fires, and VoiceOver stays silent. Reset focus to `nil` and assign it again so every failed submit is spoken. On a valid submit, clear the error so VoiceOver never lands on a stale message.
  ```swift
  @State private var submitCount = 0

  func submit() {
      guard !title.isEmpty else { error = "Enter a title"; submitCount += 1; return }
      error = nil                                  // no stale error after a good submit
      save()
  }

  .task(id: submitCount) {
      guard error != nil else { return }
      axFocus = nil
      await Task.yield()                           // let the error view mount
      axFocus = .error
  }
  ```
- Post a **layout changed** notification when part of the screen changes in place, and **screen changed** for a big context change in a custom container. In SwiftUI use `AccessibilityNotification.LayoutChanged(...)` / `.ScreenChanged(...)` (iOS 17+). The optional argument should be focus state or a string, not a SwiftUI view.
- Scope focus to one technology if needed: `@AccessibilityFocusState(for: .voiceOver)`.

DON'T
- Pass a SwiftUI value as the `argument` of UIKit `UIAccessibility.post(notification: .screenChanged, argument:)`. It is not an accessibility element and can crash. Use `@AccessibilityFocusState` instead.
- Yank focus on every update or announce chatty progress ticks. Announce the outcome.
- Use `NotificationCenter.post` to *send* accessibility notifications. Posting goes through `UIAccessibility.post` / `AccessibilityNotification`. Observing status changes uses `NotificationCenter`.

**UIKit:** `UIAccessibility.post(notification: .layoutChanged, argument: errorLabel)`, `.screenChanged` (plays the "new screen" sound), `.announcement` (a String or an attributed string), `.pageScrolled`. Focus callbacks: `accessibilityElementDidBecomeFocused()` / `DidLoseFocus()`. Use `UIAccessibility.focusedElement(using: .notificationVoiceOver)` to query focus.

---

## 7. Dynamic Type and text

Rules: all text scales, the layout adapts, and essential content never clips.

DO
- Use semantic styles: `.font(.body)`, `.headline`, `.title2`, `.caption`. Add weight with `.fontWeight(_:)` or `.bold()`, which keeps scaling.
- Scale custom fonts: `.font(.custom("Brand-Regular", size: 17, relativeTo: .body))`.
- Scale non-text dimensions next to text: `@ScaledMetric(relativeTo: .body) private var iconSize = 24.0`.
- Switch axis at accessibility sizes. Use `AnyLayout` so view identity (and state, animations) survives the change:
  ```swift
  @Environment(\.dynamicTypeSize) private var typeSize
  var body: some View {
      let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
      layout { avatar; details; Spacer(minLength: 0); price }
  }
  ```
  `ViewThatFits` is an alternative when the choice depends on space rather than the setting.
- Let text wrap: avoid `lineLimit(1)` on meaningful text. Put long screens in `ScrollView`. Use `.fixedSize(horizontal: false, vertical: true)` when a parent squeezes text.
- Constrain only when necessary, and generously: `.dynamicTypeSize(...DynamicTypeSize.accessibility3)` on a dense widget-like area. Never cap a whole app.
- For chrome that cannot grow (custom tab bars, toolbars, segmented icons) adopt the **Large Content Viewer**: `.accessibilityShowsLargeContentViewer()` (iOS 15+), or the closure form with a custom label/image. Users long-press to see an enlarged HUD.
- SF Symbols inside `Text`/`Label` scale automatically. Prefer vector assets (SF Symbols, or PDF/SVG with "Preserve Vector Data").
- Preview the extremes:
  ```swift
  #Preview("AX5") { OrderRow(order: .sample).environment(\.dynamicTypeSize, .accessibility5) }
  ```
  Also use the canvas "Variants" > Dynamic Type mode to see every size at once.
- When the project's rules ask for previews (many do), give each new or changed screen at least three named ones: light, dark, and an accessibility text size, so a reviewer sees the risky states without running the app. One preview in the default appearance does not meet that rule.
  ```swift
  #Preview("Light") { OrderRow(order: .sample) }
  #Preview("Dark") { OrderRow(order: .sample).preferredColorScheme(.dark) }
  #Preview("Dark, AX3") {
      OrderRow(order: .sample)
          .preferredColorScheme(.dark)
          .environment(\.dynamicTypeSize, .accessibility3)
  }
  ```
  Previews are design-time evidence only; they don't replace a run with real data or the checks in section 13.

DON'T
- Use `.font(.system(size: 15))` or `UIFont.systemFont(ofSize:)` for content text. It does not scale.
- Use the deprecated `sizeCategory` / `ContentSizeCategory`. Use `dynamicTypeSize` / `DynamicTypeSize`.
- Use a custom `if` view modifier (`.if(condition) { ... }`) to swap layouts. It changes view identity and breaks animations and state. Use `AnyLayout`, a ternary inside a modifier, or inert values.
- Fix heights on text containers. Use a min height or nothing.

**UIKit:** use `UIFont.preferredFont(forTextStyle:)` **and** `adjustsFontForContentSizeCategory = true` (both are needed), plus `numberOfLines = 0`. For custom fonts use `UIFontMetrics(forTextStyle: .body).scaledFont(for: base)`, and `scaledValue(for:)` for spacing. Flip `UIStackView.axis` when `traitCollection.preferredContentSizeCategory.isAccessibilityCategory`, observed with `registerForTraitChanges([UITraitPreferredContentSizeCategory.self])` (iOS 17+). Limits: `minimumContentSizeCategory` / `maximumContentSizeCategory` on any view (iOS 15+). Images: `adjustsImageSizeForAccessibilityContentSizeCategory = true` on `UIImageView`/`UIButton` images (it only acts at AX sizes), with ≥ constraints rather than fixed width/height. Large Content Viewer: `UILargeContentViewerInteraction` plus `showsLargeContentViewer`, `largeContentTitle` and `largeContentImage`. Bar items get it automatically.

---

## 8. Motion, transparency, contrast, color preferences

Read the setting **and** react when it changes mid-session. SwiftUI environment values update automatically. In UIKit read the `UIAccessibility.is...` value and observe its `...StatusDidChangeNotification`.

| Setting | SwiftUI | UIKit | Typical adaptation |
|---|---|---|---|
| Reduce Motion | `\.accessibilityReduceMotion` | `isReduceMotionEnabled` | Replace slide, zoom, parallax and spring with a fade or an instant change. Stop auto-play |
| Prefer Cross-Fade Transitions | `\.accessibilityPrefersCrossFadeTransitions` (iOS 26.4+) | `prefersCrossFadeTransitions` | Use cross-fades for custom transitions |
| Reduce Transparency | `\.accessibilityReduceTransparency` | `isReduceTransparencyEnabled` | Opaque background instead of custom blur or material |
| Increase Contrast | `\.colorSchemeContrast == .increased` | `isDarkerSystemColorsEnabled` / `traitCollection.accessibilityContrast` | High-contrast color variants, stronger borders |
| Differentiate Without Color | `\.accessibilityDifferentiateWithoutColor` | `shouldDifferentiateWithoutColor` | Add an icon, shape or text to color status |
| Bold Text | `\.legibilityWeight == .bold` | `isBoldTextEnabled` | Thicker custom strokes and weights. Text styles handle text |
| Show Borders (formerly Button Shapes) | `\.accessibilityShowBorders` (renamed from `accessibilityShowButtonShapes`, which is slated for deprecation) | `AccessibilitySettings.showBordersEnabled` (Accessibility framework, iOS 26.1); `UIAccessibility.buttonShapesEnabled` deprecated in 26.1 | Underline or border custom text buttons and controls |
| Smart Invert | `\.accessibilityInvertColors` | `isInvertColorsEnabled` | `.accessibilityIgnoresInvertColors()` on photos, video, maps |
| Dim Flashing Lights | `\.accessibilityDimFlashingLights` (iOS 17) | `MADimFlashingLightsEnabled()` (MediaAccessibility, iOS 16.4) | Tone down strobing in video and animation |
| Animated Images | `AccessibilitySettings.animatedImagesEnabled` (iOS 18) | same | Show the first frame of GIFs/stickers |

DO
- **Default to the end state.** Build the final layout first, then animate *into* it only when motion is allowed. If you do it the other way round, Reduce Motion users can get stuck with invisible or offscreen content.
  ```swift
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  .animation(reduceMotion ? nil : .spring(duration: 0.4), value: isExpanded)
  .transition(reduceMotion ? .opacity : .move(edge: .bottom))
  ```
- Prefer system materials and Liquid Glass (`.glassEffect`, system bars). They already adapt to Reduce Transparency and Increase Contrast. Your own `UIVisualEffectView` or blurred overlay needs a manual fallback (`effect = nil` plus a solid color).
- Define colors in the asset catalog with Dark **and** High Contrast appearances. Use semantic colors (`.primary`, `.secondary`, `Color(.label)`) for text.
- Check contrast: 4.5:1 for body text, 3:1 for large text and essential UI glyphs. Use the Accessibility Inspector color contrast calculator.
- Bundle several preference reads into one small helper or a custom `EnvironmentValues` entry when many views need the same rule.

DON'T
- Convey state by color alone (red/green dots, a colored border on an error field).
- Make auto-advancing carousels or looping video without a pause control.
- Use `.animation(_:)` without `value:`, which is deprecated and animates unrelated changes.

---

## 9. Voice Control and Switch Control

**Voice Control** (spoken "Tap Favorite", "Show names", "Show numbers", "Show grid") uses your accessibility labels as speakable names. It cannot run together with VoiceOver.

DO
- Give short, sayable alternatives when the label is long or ambiguous. The first entry is the one shown in the "Show names" overlay:
  ```swift
  .accessibilityInputLabels(["Settings", "Preferences", "Gear"])
  ```
  UIKit: `accessibilityUserInputLabels`. Localize them unless they are user data.
- When the accessibility label differs from the text on screen, include the visible title in the input labels too (ideally first). Users say what they see; if "Save draft" is printed but only "Store" is speakable, the command fails.
- Make flattened rows a single element (`.combine`/`.ignore`). Otherwise the overlay badges every child.
- Test by turning Voice Control on and saying "Show names" and "Show numbers": missing badges mean missing labels or non-interactive custom views.

**Switch Control** scans elements in order and offers menus of actions. If something works with Voice Control, it generally works with Switch Control, since both rely on the same labels and actions.

DO
- Rely on custom actions (section 4). Switch Control lists them, with images.
- Make non-control views that respond to gestures discoverable: SwiftUI `.accessibilityRespondsToUserInteraction(true)` (iOS 15+). UIKit: `accessibilityRespondsToUserInteraction = true`.
- When `UIAccessibility.isSwitchControlRunning` (SwiftUI `\.accessibilitySwitchControlEnabled`), relax timeouts (OTP screens, toasts that vanish) and confirm destructive actions.
- For scattered layouts in UIKit, `accessibilityNavigationStyle = .combined` plus an explicit `accessibilityElements` order gives a sane scan order.
- Around a long custom animation, post `.pauseAssistiveTechnology` then `.resumeAssistiveTechnology` (UIKit, Switch Control). Always balance the two.

DON'T
- Hide functionality behind multi-finger gestures, precise drags or timed holds without an alternative.

---

## 10. Custom content and speech control

**Custom content** (iOS 14 UIKit, iOS 15 SwiftUI) lets dense elements keep their label short while offering details on request ("More Content" rotor):

```swift
extension AccessibilityCustomContentKey {
    static let calories = AccessibilityCustomContentKey("Calories")
    static let prepTime = AccessibilityCustomContentKey("Prep time")
}

RecipeCard(recipe)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(recipe.title)
    .accessibilityCustomContent(.prepTime, recipe.prepTimeText, importance: .high) // spoken with the label
    .accessibilityCustomContent(.calories, "\(recipe.calories)")
```

- DO use it for photo metadata, product specs and recipe facts. Hide the visible duplicates of that info.
- DON'T mark more than one item `.high`. High-importance content is read every time.
- UIKit: conform to `AXCustomContentProvider` and return `[AXCustomContent(label:value:)]` from `accessibilityCustomContent`.

**Speech shaping** (SwiftUI `Text` modifiers):
- `.speechSpellsOutCharacters()` for codes and serials.
- `.speechAlwaysIncludesPunctuation()` for code.
- `.speechAdjustedPitch(_:)`.
- `.speechAnnouncementsQueued()`.
- `AttributedString` with `accessibilitySpeechPhoneticNotation` (IPA) for names VoiceOver mispronounces.
- iOS 27: `AttributedString` attribute `accessibilitySpeechSSML` (Accessibility framework) carries SSML markup for finer pronunciation control (pauses, say-as, emphasis). Gate with `#available(iOS 27, *)` and keep a plain label as the fallback.

**Text context:** `.accessibilityTextContentType(.sourceCode | .messaging | .narrative | .spreadsheet | .console | .fileSystem | .wordProcessing)`. UIKit: `accessibilityTextualContext`. VoiceOver adjusts how it reads punctuation and navigation.

**Custom text engines** (TextKit or Core Text readers not backed by `UITextView`) must adopt `UIAccessibilityReadingContent` (line number for a point, content and frame per line in screen coordinates, page content). Prefer `UITextView`/`Text` and avoid this.

---

## 11. Images, charts, custom drawing

DO
- Images: `Image(decorative: "divider")` for decoration. Otherwise give a meaningful label (`Image("avatar").accessibilityLabel("Profile photo of \(name)")`). For user photos, consider the system's image descriptions and keep the `.isImage` trait.
- Swift Charts are accessible by default: VoiceOver reads marks and offers **Audio Graphs**. Improve them with `.accessibilityLabel` and `.accessibilityValue` on marks, and hide decorative rule marks.
- Custom charts (`Canvas`, `Path`, Core Graphics): provide `.accessibilityChartDescriptor(_:)` with a type that conforms to `AXChartDescriptorRepresentable`, so users get Audio Graphs and data navigation. Also expose children, e.g.:
  ```swift
  Canvas { ctx, size in drawBars(ctx, size) }
      .accessibilityLabel("Weekly steps")
      .accessibilityChildren {
          HStack { ForEach(days) { d in Rectangle().accessibilityLabel(d.name).accessibilityValue("\(d.steps) steps") } }
      }
  ```
- Non-rectangular hit areas: SwiftUI `.contentShape(Circle())`. In UIKit override the `accessibilityPath` getter, which returns a `UIBezierPath` in screen coordinates. Compute it on demand so it follows scrolling.
- Spoken color names for color pickers: `AXNameFromColor(_:)` (Accessibility framework).

DON'T
- Bake essential text into images. If you must, put that text in the label.
- Let a map, photo or video invert under Smart Invert.

---

## 12. Other settings and rare APIs (one line each)

- `AccessibilitySettings` (Accessibility framework, iOS 18): `animatedImagesEnabled`, `prefersNonBlinkingTextInsertionIndicator`, `prefersHorizontalTextLayout`, `isAssistiveAccessEnabled`, each with a change notification. `AccessibilitySettings.openSettings(for:)` deep-links to a few Settings panes (async, throws).
- **Assistive Access** (iOS 17+): a simplified system mode. Detect with `\.accessibilityAssistiveAccessEnabled` (iOS 18). Test your layout in the reduced frame. Opt into full screen with the `UISupportsFullScreenInAssistiveAccess` Info.plist key. SwiftUI apps can provide a dedicated simplified scene with the `AssistiveAccess` scene type (iOS 26).
- `.accessibilityZoomAction { action in }` for custom zoomable views (pair it with an announcement).
- `.accessibilityDirectTouch(...)` (iOS 17+) for areas like instruments or signatures that must get raw touches under VoiceOver.
- Custom tab bar: `.accessibilityAddTraits(.isTabBar)` on the container, and `.isSelected` on the current tab.
- UIKit drag and drop without system drag APIs: `accessibilityDragSourceDescriptors` / `accessibilityDropPointDescriptors` with `UIAccessibilityLocationDescriptor`.
- If you use a three-finger double-tap gesture, call `UIAccessibility.registerGestureConflictWithZoom()`. Better: don't use that gesture.
- `UIAccessibility.zoomFocusChanged(zoomType:toFrame:in:)` steers Zoom to custom-drawn focus. Rarely needed.
- Media: honor `UIAccessibility.isClosedCaptioningEnabled` / Audio Descriptions in custom players. Prefer `AVPlayerViewController`/`VideoPlayer`, which handle these.
- Shake to Undo off (`UIAccessibility.isShakeToUndoEnabled == false`): provide a visible Undo.
- **App Store Accessibility Nutrition Labels** (2025+): declare supported features (VoiceOver, Voice Control, Larger Text, Sufficient Contrast, Dark Interface, Differentiate Without Color, Reduced Motion, Captions, Audio Descriptions) in App Store Connect, and claim only what you have tested on common tasks.

---

## 13. Testing workflow

Use the layers in order. Automate the cheap parts and do the human pass on device.

**1. Automated audit in UI tests (Xcode 15+, iOS 17+ runtime).** One test per key screen:
```swift
@MainActor
func testCheckoutAccessibility() throws {
    let app = XCUIApplication()
    app.launch()
    app.buttons["Checkout"].tap()
    try app.performAccessibilityAudit()                   // all audit types
    // Narrow scope / suppress known false positives:
    try app.performAccessibilityAudit(for: [.dynamicType, .contrast, .sufficientElementDescription]) { issue in
        issue.auditType == .contrast && issue.element?.label == "Brand logo"   // true = ignore this issue
    }
}
```
Audit types include `.contrast`, `.elementDetection`, `.hitRegion`, `.sufficientElementDescription`, `.dynamicType`, `.textClipped`, `.trait`, `.action`, `.parentChild`. Failures appear as test failures with element details. Ignore issues only narrowly and with a comment. The audit does not prove usability: it catches missing labels, tiny targets, clipped text and contrast.

**1a. Custom adjustable controls in UI tests.** On iOS, `XCUIElement` has no `increment()` / `decrement()`, and `adjust(toNormalizedSliderPosition:)` works only on real sliders (`Slider` / `UISlider`) — calling it on a custom rating or stepper fails. Instead: query the control once by `accessibilityIdentifier`, assert it is a single element with the expected `label` and `value` ("3 of 5 stars"), change it by tapping a point (`element.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()`) and assert the new `value`; unit-test the increment/decrement/clamping logic directly (keep it in a plain function the adjustable action calls); and cover the swipe-up/down path with the VoiceOver service below on iOS 27, or by hand on a device.

**1b. Drive VoiceOver from UI tests (Xcode 27, iOS 27 runtime).** `XCUIDevice.shared.voiceOverService` (`XCUIVoiceOverService`) can `enable()`, `moveForward()` / `moveBackward()`, `moveIn()` / `moveOut()` and read `currentSpeech()`; each step returns an output whose `utterance` is what VoiceOver would say. Use it to lock in focus order and spoken labels for key flows, then `disable()` in teardown. All calls throw. Whether it runs in the Simulator or needs a device: **verify**. It complements, not replaces, the device pass below.
```swift
@MainActor
func testCheckoutVoiceOverOrder() throws {
    let app = XCUIApplication(); app.launch()
    let vo = XCUIDevice.shared.voiceOverService
    try vo.enable(); defer { try? vo.disable() }
    XCTAssertEqual(try vo.moveForward().utterance, "Checkout, heading")
}
```

**2. Xcode tools.**
- **Accessibility Inspector** (Xcode > Open Developer Tool, or `open -a "Accessibility Inspector"`). Target the Simulator or a device.
  - *Inspection*: hover or step to see label, value, traits, actions and hierarchy.
  - *Audit*: run on the current screen. Treat results phrased as "Potentially ..." as leads, not certainties.
  - *Settings*: live-toggle Dynamic Type, Reduce Motion, Invert Colors and Increase Contrast.
  - The color contrast calculator is under the Window menu.
- **Environment Overrides** (debug bar while running): text size, Bold Text, Increase Contrast, Reduce Transparency, Reduce Motion, Differentiate Without Color, Smart Invert, Button Shapes / Show Borders, On/Off Labels, Grayscale. Fastest loop for preferences. Xcode 27 Previews can also override Increase Contrast and Control Borders.
- **Previews**: `#Preview` with `.environment(\.dynamicTypeSize, .accessibility5)` and the canvas Variants (Dynamic Type, color scheme). The Xcode canvas also has an accessibility inspector.

**3. Device pass (non-negotiable before shipping a feature).** The Simulator has no VoiceOver.
- Set the **Accessibility Shortcut** (Settings > Accessibility > Accessibility Shortcut) to VoiceOver, Voice Control, Switch Control and Smart Invert. Triple-click the side button to toggle. Add the Text Size control to Control Center (it can be set per app).
- **VoiceOver + Screen Curtain** (three-finger triple-tap): starting from launch, complete the feature's main task blind. Swipe through every element and check the order, labels, actions rotor and escape gesture.
- **Largest AX text size**: every screen, looking for clipping, overlap, truncation and unreachable buttons.
- **Voice Control**: "Show names" and "Show numbers" on each screen.
- Compare tricky patterns against Apple's own apps with the Inspector.

DON'T
- Rely on the audit alone. It cannot judge whether a label makes sense or whether an order is logical.
- Ship a gesture-driven or custom-drawn feature without a VoiceOver device run.
