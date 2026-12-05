# Dark Mode, Materials, and Liquid Glass

Purpose: make every screen correct in light, dark, and increased-contrast appearances, and use system materials instead of hand-made translucency.
Min iOS: Dark Mode 13; SwiftUI materials 15; Liquid Glass 26. Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [HIG: Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode) · [HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials) · [HIG: Color](https://developer.apple.com/design/human-interface-guidelines/color) · [UIDesignRequiresCompatibility](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility)

## Checklist

- [ ] Use semantic colors: `Color.primary/.secondary`, `.foregroundStyle(.secondary)`, `Color(.systemBackground)`, `Color(.secondarySystemBackground)`, `UIColor.label`, `.separator`, etc. No hard-coded `.white`/`.black` for backgrounds or text.
- [ ] Custom brand colors live in the asset catalog with Any/Dark (and High Contrast) variants; reference them as `Color("Brand")` or generated symbols `Color.brand` (Xcode 15+ asset symbols).
- [ ] Images/illustrations that don't read on dark backgrounds get a dark variant in the asset catalog, or use SF Symbols / template rendering.
- [ ] Prefer stock controls and system backgrounds; they adapt (and pick up elevation) automatically.
- [ ] Force an appearance only with `.preferredColorScheme(_:)` (SwiftUI) or `overrideUserInterfaceStyle` (UIKit window/VC), and only when the user chose it in your settings.
- [ ] Contrast: at least 4.5:1 for body text (WCAG AA), 3:1 for large text; aim higher (7:1) for small custom text. Check both appearances.
- [ ] React to `@Environment(\.colorSchemeContrast) == .increased` (or `UIAccessibility.isDarkerSystemColorsEnabled`) for custom colors; asset catalog High Contrast variants handle most of it.
- [ ] Use materials (`.background(.ultraThinMaterial)`, `.regularMaterial`, `UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))`) instead of semi-transparent color layers.
- [ ] Content on materials uses hierarchical styles (`.secondary`, `.tertiary`) so it gets vibrancy.
- [ ] Respect Reduce Transparency (`@Environment(\.accessibilityReduceTransparency)`) for custom blur stacks; system materials already handle it.
- [ ] Liquid Glass (iOS 26+): build with the current Xcode (27) and let system bars, sheets, tab bars, toolbars adopt it; remove custom bar backgrounds that fight it. iOS 27 adds no new public glass API; the refreshed materials come from recompiling.
- [ ] Don't assume glass is clear: iOS 27 gives users a system setting that moves glass between clear and more opaque (exact setting name **verify**; no public API to read it was found in the 27.2 SDK). Check legibility at both ends, plus Reduce Transparency and Increase Contrast.

## Gotchas

- Setting `.environment(\.colorScheme, .dark)` only affects that subtree (and doesn't change the window/status bar); it's for previews or a deliberately dark component, not for app-wide theming.
- `traitCollectionDidChange` is deprecated since iOS 17; use `registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, previous) in ... }`. Better: don't observe at all; use dynamic colors and let the system re-resolve.
- `CGColor` and `CALayer` colors (`layer.borderColor`, `shadowColor`) do **not** update automatically. Resolve them with `color.resolvedColor(with: traitCollection).cgColor` on trait change, or avoid layer colors.
- The system flips the trait collection to the other appearance briefly when the app backgrounds (to snapshot both for the app switcher). Never run side effects (analytics, network, persistence) in trait-change handlers.
- Elevation: in dark mode, modal/elevated content uses brighter variants of `systemBackground`. This only works if you use the semantic background colors; you can read `traitCollection.userInterfaceLevel` but not set it.
- Programmatic dynamic colors: `UIColor { $0.userInterfaceStyle == .dark ? dark : light }` and wrap with `Color(uiColor:)` in SwiftUI. Reading `colorScheme` in a view body and branching colors works but doesn't propagate to UIKit-hosted content.
- Don't use pure black `#000` content panels on top of `systemBackground` dark; it destroys elevation cues. Pure white text on pure black at full brightness causes halation for some users; semantic label colors are tuned for this.
- Shadows are nearly invisible in dark mode; use separators or elevated backgrounds for depth.
- Liquid Glass (iOS 26): it's for the controls/navigation layer floating above content, not for content cells or whole backgrounds. Don't stack glass on glass. SwiftUI: `.glassEffect(_:in:)`, `GlassEffectContainer` for grouped/morphing elements, `.buttonStyle(.glass)` / `.glassProminent`; UIKit: `UIVisualEffectView(effect: UIGlassEffect())`. Variants: `Glass.regular`, `.clear`, `.identity`, refined with `.tint(_:)` and `.interactive()`; UIKit also has `UIGlassEffect(style:)` and `UIGlassContainerEffect`.
- `UIDesignRequiresCompatibility = YES` (the iOS 26 transition opt-out) is ignored when you build with the iOS 27 SDK. Delete the key and fix whatever it was hiding.
- The `.automatic` scroll-edge effect looks different on iOS 27; recheck any screens that force `.soft` / `.hard`.
- Book sample bug: a label showing "Light" while in dark mode came from inverted logic; test the actual state, don't copy.

## Snippet

```swift
struct BadgeView: View {
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        Label("Synced", systemImage: "checkmark.icloud")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(contrast == .increased ? Color.primary : Color.secondary)
            .padding(8)
            .background(.regularMaterial, in: .capsule)
    }
}

#Preview("Dark") { BadgeView().preferredColorScheme(.dark) }
#Preview("Light") { BadgeView() }
```

## Testing/debugging

- Xcode Previews: variants / Canvas Device Settings to show light + dark (and Dynamic Type) side by side.
- Running app: Xcode debug bar → Environment Overrides (appearance, contrast, text size).
- Device: Control Center Dark Mode toggle; Settings → Accessibility → Display & Text Size → Increase Contrast, Reduce Transparency.
- Accessibility Inspector → Color Contrast Calculator; Xcode Accessibility audit (`XCUIApplication().performAccessibilityAudit()` in UI tests) flags contrast issues.
- Screenshot every main screen in both appearances in UI tests or snapshot tests.
