# AirPrint and AirDrop / Sharing Custom Types

Purpose: print content via `UIPrintInteractionController`, and share (AirDrop, Messages, Files) your own model types through the share sheet.
Min iOS: printing 4.2+; `UTType` 14+; `Transferable` / `ShareLink` 16+.

Apple docs: [UIPrintInteractionController](https://developer.apple.com/documentation/uikit/uiprintinteractioncontroller) · [Core Transferable](https://developer.apple.com/documentation/coretransferable) · [HIG: Printing](https://developer.apple.com/design/human-interface-guidelines/printing)

## Printing

There is no SwiftUI printing API on iOS (none in the iOS 27 SDK); call UIKit's controller from a SwiftUI action. It isn't tied to a view controller.

### Checklist

- [ ] Use `UIPrintInteractionController.shared`; check `UIPrintInteractionController.isPrintingAvailable` only if you hide the UI when unavailable.
- [ ] Set exactly one content source: `printingItem`/`printingItems` (UIImage, URL, Data incl. PDF), **or** `printFormatter`, **or** `printPageRenderer`.
- [ ] Set `UIPrintInfo`: `jobName` (shows in the print center), `outputType` (`.general`, `.photo`, `.grayscale`, `.photoGrayscale`), `orientation`, `duplex`.
- [ ] Add `UIApplicationSupportsPrintCommand = YES` to Info.plist and implement `printContent(_:)` on a responder so ⌘P works (iPad keyboards, Mac Catalyst).
- [ ] For rich layouts, generate a PDF (SwiftUI `ImageRenderer` into a PDF context, or `UIGraphicsPDFRenderer`) and print the Data.

### Gotchas

- Content properties are mutually exclusive: setting `printingItem(s)` clears the formatter and renderer, and vice versa. Last one set wins.
- Formatters: `UISimpleTextPrintFormatter` (plain/attributed), `UIMarkupTextPrintFormatter` (HTML), and `viewPrintFormatter()` from web/text views. `UIPrintPageRenderer` subclass for headers, footers, page counts.
- `printerID` on `UIPrintInfo` is read-only from your side; you can't preselect a printer.
- iPad: historically requires `present(from:in:animated:)` (popover anchor). That variant also works on iPhone, so using it everywhere avoids idiom branching. Verify `present(animated:)` behavior on current iPadOS before relying on it.
- Don't print a screenshot of a scroll view; render the full content to PDF.

```swift
@MainActor
func printReport(_ pdf: Data, name: String) {
    let info = UIPrintInfo.printInfo()
    info.jobName = name
    info.outputType = .general
    let controller = UIPrintInteractionController.shared
    controller.printInfo = info
    controller.printingItem = pdf
    controller.present(animated: true)
}

@MainActor
func makePDF<V: View>(_ view: V, size: CGSize) -> Data {
    let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
    let data = NSMutableData()
    var box = CGRect(origin: .zero, size: size)
    guard let consumer = CGDataConsumer(data: data),
          let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
    renderer.render { _, draw in
        ctx.beginPDFPage(nil); draw(ctx); ctx.endPDFPage()
    }
    ctx.closePDF()
    return data as Data
}
```

## AirDrop and sharing

There is no AirDrop framework: anything shared through the share sheet gets AirDrop. Text, URLs, and images work out of the box.

### Checklist

- [ ] SwiftUI: `ShareLink(item:preview:)`; UIKit: `UIActivityViewController`, and on iPad set `popoverPresentationController?.sourceItem` (iOS 16+) or `sourceView`/`sourceRect`.
- [ ] Don't add `.airDrop` to `excludedActivityTypes` without a reason.
- [ ] Make models `Codable` by default: it unlocks files, JSON, and `CodableRepresentation` for free.
- [ ] Custom type recipe:
  1. Info → Exported Type Identifiers: identifier `com.yourco.recipe`, Conforms To `public.data, public.json` (or `public.content`), file extension.
  2. Info → Document Types: same identifier, Handler Rank `Owner`.
  3. `LSSupportsOpeningDocumentsInPlace = YES` (Xcode warns about it once Document Types exist; restart Xcode if the warning sticks after adding it).
  4. `extension UTType { static let recipe = UTType(exportedAs: "com.yourco.recipe") }`.
  5. Conform the model to `Transferable` and share it.
  6. Receive in `.onOpenURL` (SwiftUI) or `scene(_:openURLContexts:)` (UIKit).
- [ ] UIKit sending without Transferable: an `NSObject` conforming to `UIActivityItemSource` that returns the file URL/Data and the type identifier from `activityViewController(_:dataTypeIdentifierForActivityType:)`.

### Gotchas

- The identifier in `UTType(exportedAs:)` must exactly match the Info.plist export, or you get runtime warnings and the receiver won't route the file to you.
- Representation order in `transferRepresentation` matters: most specific first, then fallbacks (e.g. a `ProxyRepresentation` to plain text or URL) so apps that don't know your type still get something.
- Incoming URLs may be security scoped. Pair every `startAccessingSecurityScopedResource()` with `stopAccessingSecurityScopedResource()` (`defer`); the book's samples leak it.
- Read and decode the file immediately (or copy it into your container); don't hold the URL for later.
- `SharePreview` needs a title and ideally an image/icon; otherwise the share sheet header looks broken.
- The same `Transferable` conformance powers drag and drop and copy/paste; design it once.

```swift
struct Recipe: Codable, Identifiable, Transferable {
    var id = UUID(); var title: String; var steps: [String]
    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: .recipe)
        ProxyRepresentation(exporting: \.title)        // fallback for apps that don't know .recipe
    }
}

ShareLink(item: recipe, preview: SharePreview(recipe.title, image: Image(systemName: "fork.knife")))

.onOpenURL { url in
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    if let data = try? Data(contentsOf: url),
       let recipe = try? JSONDecoder().decode(Recipe.self, from: data) { store.import(recipe) }
}
```

## Testing/debugging

- Printing: Simulator offers "Printer Simulator" (Xcode → Open Developer Tool, availability varies by Xcode, verify) or print to PDF preview; test real printers for duplex/photo output.
- Test ⌘P with a hardware keyboard on iPad.
- AirDrop: needs two real devices. Also test "Save to Files" then opening the file from Files, which exercises the same import path.
- Check the receiving app is offered for your type in the share sheet / Files "Open in"; if not, recheck UTType conformance and Document Types.
