# PencilKit (and Apple Pencil interactions)

Purpose: low-latency drawing and handwriting with Apple's canvas, tool picker, and Pencil gestures instead of a homemade ink engine.

Min iOS: 13 (PencilKit). New inks (monoline, fountain pen, watercolor, crayon) + `PKContentVersion`: 17. Pencil Pro squeeze / new tap APIs: 17.5. Custom tool picker items (`PKToolPickerCustomItem`): 18.

Apple docs: [PencilKit](https://developer.apple.com/documentation/pencilkit) · [HIG: Apple Pencil and Scribble](https://developer.apple.com/design/human-interface-guidelines/apple-pencil-and-scribble)

## Checklist

- [ ] Use `PKCanvasView` (a `UIScrollView` subclass). There is no SwiftUI PencilKit view; wrap it in `UIViewRepresentable` (SwiftUI's `Canvas` is unrelated immediate-mode drawing).
- [ ] Tool picker: create a `PKToolPicker`, `addObserver(canvas)`, `setVisible(true, forFirstResponder: canvas)`, then `canvas.becomeFirstResponder()`. Keep a strong reference to the picker.
- [ ] Persist `canvas.drawing.dataRepresentation()`; restore with `PKDrawing(data:)`. Show a loading state for large drawings and load off the main thread.
- [ ] Provide your own Undo/Redo buttons in compact width (the tool picker hides them there), wired to the canvas `undoManager`. Update visibility on trait changes (`registerForTraitChanges` iOS 17+, or SwiftUI size class).
- [ ] Adopt `PKToolPickerObserver` and use `toolPicker.frameObscured(in:)` to inset content so the picker doesn't cover it.
- [ ] Choose `drawingPolicy`: `.default` (respects the system "Only Draw with Apple Pencil" setting, `UIPencilInteraction.prefersPencilOnlyDrawing`), `.anyInput`, or `.pencilOnly`.
- [ ] Respect Pencil double-tap / squeeze preferences (`UIPencilInteraction.preferredTapAction`, `.preferredSqueezeAction`). If you can't honor them, only do non-destructive mode switches.
- [ ] Set `maximumSupportedContentVersion` on the canvas and tool picker if drawings must open on older OS versions.
- [ ] Offer full-page screenshots via `UIScreenshotService` delegate returning PDF data for long canvases.
- [ ] Consider a left/right-handed option for custom floating controls.

## Gotchas

- Tool picker visibility follows first-responder status, including inside SwiftUI. If the picker vanishes, something else became first responder (a text field, a sheet).
- One tool picker per window. Do not create one per canvas in a multi-canvas UI; share it and switch the observer/first responder.
- `PKStroke.path` points are B-spline control points, not the rendered line. To sample the stroke use `stroke.path.interpolatedPoints(by: .distance(10))` (or `.time`/`.parametricStep`).
- `PKDrawing.image(from:scale:)` renders using the current trait collection; in Dark Mode, ink colors are adapted (black becomes white). Wrap in `UITraitCollection(userInterfaceStyle: .light).performAsCurrent { ... }` for exports/thumbnails.
- PencilKit adapts ink to Dark Mode on screen automatically; set `overrideUserInterfaceStyle = .light` on the canvas if the "paper" must stay white.
- Drawings using iOS 17+ inks report a newer `requiredContentVersion`; opening them on older systems degrades or fails. Check before syncing to older devices.
- Assigning a huge `drawing` on the main thread blocks; decode `PKDrawing(data:)` in a background task, then assign on main.
- `canvasViewDrawingDidChange` fires per stroke; debounce autosave.
- PDF coordinates for the screenshot service have a bottom-left origin.
- Scribble (handwriting into text fields) works automatically for `UITextField`/`TextField`; for writing into empty space use `UIIndirectScribbleInteraction`. Disable Scribble on canvases with `UIScribbleInteraction` delegate if it fights drawing.
- iOS 16+ removed the need for opaque-nav-bar hacks to reduce latency near blur views.

## Snippet

```swift
struct DrawingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.drawing = drawing
        canvas.drawingPolicy = .default
        canvas.delegate = context.coordinator
        let picker = context.coordinator.toolPicker
        picker.addObserver(canvas)
        picker.setVisible(true, forFirstResponder: canvas)
        DispatchQueue.main.async { canvas.becomeFirstResponder() } // after it is in a window
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        if canvas.drawing != drawing { canvas.drawing = drawing }
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        let parent: DrawingCanvas
        let toolPicker = PKToolPicker()
        init(_ parent: DrawingCanvas) { self.parent = parent }
        func canvasViewDrawingDidChange(_ canvas: PKCanvasView) { parent.drawing = canvas.drawing }
    }
}
```

Pencil Pro squeeze (iOS 17.5+): add a `UIPencilInteraction` with a delegate implementing `pencilInteraction(_:didReceiveSqueeze:)`, check `UIPencilInteraction.preferredSqueezeAction`, and use `squeeze.hoverPose` to place a palette near the tip.

## Testing/debugging

- Simulator accepts mouse input as touch; with `.default` policy and "Only Draw with Apple Pencil" off, the mouse draws. Real latency, pressure, tilt, hover, squeeze, and barrel roll need a device and Pencil.
- Test compact width (Slide Over / narrow window) to verify your Undo/Redo buttons appear.
- Test Dark Mode exports and thumbnails.
- Round-trip `dataRepresentation()` and compare stroke counts after app relaunch.
