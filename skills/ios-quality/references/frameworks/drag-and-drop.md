# Drag and Drop

Purpose: let people move, copy, and reorder content within your app and across apps (iPad split view, iPhone within-app, Mac Catalyst).
Min iOS: UIKit 11 (iPad), 15 within-app on iPhone; SwiftUI `onDrag`/`onDrop` 13.4/14; `draggable`/`dropDestination` 16.

Apple docs: [Core Transferable](https://developer.apple.com/documentation/coretransferable) · [HIG: Drag and drop](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop)

## Choose the API

- SwiftUI: `.draggable(_:)` + `.dropDestination(for:)` with `Transferable` models (preferred). `.onDrag` / `.onDrop(of:delegate:)` with `NSItemProvider` only when you need `DropDelegate` callbacks (enter/update/exit, custom validation) or UTType-level control.
- Lists: `ForEach(...).onMove` for reorder, `.onInsert(of:)` for drops into a list; no drag code needed for simple reordering.
- iOS 27: `ForEach(...).reorderable()` + `.reorderContainer(for:move:)` reorders inside grids, stacks and custom layouts too (and across collections with a collection ID); you apply the `ReorderDifference` to the model. Add VoiceOver move actions; it isn't accessible by itself.
- UIKit: `UIDragInteraction` / `UIDropInteraction` on any view; `UITableView`/`UICollectionView` `dragDelegate`/`dropDelegate`.
- SwiftUI multi-item drag containers (`dragContainer(for:in:_:)`, `draggable(containerItemID:containerNamespace:)`, `dragContainerSelection(_:)`) are iOS 27 (macOS 26); the drop-session API (`dropDestination(for:isEnabled:action:)` with a `DropSession`) is iOS 26, and the older location-based `dropDestination(for:action:isTargeted:)` is marked for future deprecation.

## Checklist

- [ ] Payload is `Transferable` (SwiftUI) or `NSItemProvider` with `NSItemProviderWriting`/`Reading` (UIKit custom types). Reuse the same conformance as share/copy.
- [ ] Offer multiple representations (your type first, then text/URL/image fallbacks) so drops into other apps work.
- [ ] Drop targets show a clear highlighted state while targeted (`isTargeted` binding / `sessionDidEnter`/`Exit`).
- [ ] Drop proposal matches intent: `.move` within the same container/app, `.copy` across apps; `.forbidden` with feedback when invalid.
- [ ] Be lenient: accept the drop anywhere reasonable in the target, not only on a tiny hit area.
- [ ] Support multi-item drags (UIKit `itemsForAddingTo` for "flocking"; SwiftUI collections can drag arrays of `Transferable`).
- [ ] Table/collection views: set `dragInteractionEnabled = true` on iPhone (defaults off there), plus delegates.
- [ ] Register drops with the undo manager (`@Environment(\.undoManager)`), and offer a visible undo for destructive moves.
- [ ] Spring loading on containers that open on hover (`UISpringLoadedInteraction`, `.springLoadingBehavior(.enabled)` in SwiftUI); buttons and tab bars already support it.
- [ ] VoiceOver: provide accessibility drag/drop points (`accessibilityDragPoint`/`accessibilityDropPoint`, `UIAccessibilityLocationDescriptor`) or alternative actions (move up/down) for reordering.

## Gotchas

- `NSItemProvider` loading is async and calls back on a background queue. Hop to the main actor before touching UI or `@Observable` UI state.
- Data from other apps is untrusted: validate size/type and handle decode failures.
- iOS 27: a `UIDragInteraction` session may start without a user gesture (e.g. when Siri reads drag content). Keep `sessionWillBegin` free of animations and modal UI; do visual work once the session actually moves.
- Diffable data sources + reordering: subclass `UITableViewDiffableDataSource` and override `tableView(_:canMoveRowAt:)` / `moveRowAt` to update the snapshot; the delegate alone isn't enough. (Collection views: `reorderingHandlers` on the diffable data source, iOS 14+.)
- `dropDestination` closures receive the decoded items; returning `false` signals failure. For drops onto a `List`/`ForEach` use `.dropDestination(for:) { items, index in }` on `ForEach` (iOS 16+) to get an insertion index.
- Drag previews: default preview is a snapshot of the view, which can look wrong for cells with backgrounds/corners. UIKit: `UIDragPreviewParameters` with `visiblePath`; SwiftUI: `.draggable(item) { PreviewView() }` and `.contentShape(.dragPreview, ...)`.
- On iPhone, drag and drop works within your app; cross-app drags require iPad/Mac multitasking. Don't make a core flow drag-only.
- A drop that copies from another app should not delete the source; `.move` across apps is not a thing.
- Long-press to drag conflicts with context menus and long-press gestures; test both together.

## Snippet

```swift
struct Board: View {
    @State private var todo: [Card] = Card.samples      // Card: Codable, Transferable, Identifiable
    @State private var done: [Card] = []
    @State private var targeted = false

    var body: some View {
        HStack(alignment: .top) {
            Column(cards: todo)
            Column(cards: done)
                .background(targeted ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 12))
                .dropDestination(for: Card.self) { cards, _ in
                    let ids = Set(cards.map(\.id))
                    todo.removeAll { ids.contains($0.id) }
                    done.append(contentsOf: cards.filter { c in !done.contains { $0.id == c.id } })
                    return true
                } isTargeted: { targeted = $0 }
        }
    }
}

struct Column: View {
    let cards: [Card]
    var body: some View {
        VStack { ForEach(cards) { card in CardView(card: card).draggable(card) } }
            .frame(maxWidth: .infinity, minHeight: 200)
    }
}
```

## Testing/debugging

- Test on iPad with two apps side by side (drag to Notes/Files and back) and on iPhone within the app.
- Simulator: click-hold then drag works; multi-item: start a drag, then tap other items with another "finger" (hold Option in Simulator for pinch, limited; real device is more reliable).
- Mac Catalyst / Designed for iPad on Mac: verify drops from Finder.
- UI tests: `XCUIElement.press(forDuration:thenDragTo:)` covers simple drags.
