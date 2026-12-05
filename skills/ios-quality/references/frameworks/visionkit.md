# VisionKit (and when to drop to Vision)

Purpose: ready-made camera/image UI for live text and barcode scanning, Live Text on images, and document scanning.

Min iOS: 13 (`VNDocumentCameraViewController`). 16 (`DataScannerViewController`, `ImageAnalyzer`/`ImageAnalysisInteraction`). Subject lifting in analysis: 17. Swift-native Vision API (`RecognizeTextRequest`, async `perform`): 18. Document structure request (`RecognizeDocumentsRequest`): 26.

Apple docs: [VisionKit](https://developer.apple.com/documentation/visionkit) · [Vision](https://developer.apple.com/documentation/vision)

VisionKit = UI components. Vision = low-level requests on images you already have (no UI).

## Checklist

- [ ] Info.plist `NSCameraUsageDescription` for scanners.
- [ ] `DataScannerViewController`: check `DataScannerViewController.isSupported` (hardware: A12+ with Neural Engine) and `.isAvailable` (camera permission, restrictions) before offering the feature; hide the entry point otherwise.
- [ ] Narrow `recognizedDataTypes`: `.text(languages: ["en-US"], textContentType: .emailAddress)` or `.barcode(symbologies: [.qr, .ean13])`. Fewer types/languages = faster, more accurate. Default languages to the user's locale.
- [ ] Call `try scanner.startScanning()` after presentation; `stopScanning()` when dismissing.
- [ ] Use the delegate (`didTapOn`, `didAdd`, `didUpdate`, `didRemove`, `becameUnavailableWithError`) or the async `recognizedItems` stream; handle unavailability mid-session (permission revoked, camera taken by another app).
- [ ] `ImageAnalysisInteraction`: set `preferredInteractionTypes` explicitly (default is none: `.automatic`, `.textSelection`, `.dataDetectors`, `.imageSubject`, `.visualLookUp`), run `ImageAnalyzer().analyze(image, configuration:)`, then assign to `interaction.analysis`. Check `ImageAnalyzer.isSupported`.
- [ ] Document camera: check `VNDocumentCameraViewController.isSupported`; in delegate callbacks (finish, cancel, fail) YOU dismiss the controller.
- [ ] OCR scanned pages with Vision text recognition (`.accurate` level + language correction for stills).
- [ ] Do recognition off the main thread; update UI on the main actor.
- [ ] SwiftUI: wrap with `UIViewControllerRepresentable` (no native SwiftUI views for these as of the iOS 27 SDK).

## Gotchas

- `isSupported` is false in the Simulator for `DataScannerViewController`; you need a device to test scanning at all.
- `qualityLevel` (`.fast`, `.balanced`, `.accurate`) is fixed at init. `.accurate` is for small text/barcodes at a distance; `.fast` for live tracking speed. `isHighFrameRateTrackingEnabled` costs battery.
- `recognizesMultipleItems: false` still reports items through the same callbacks; don't assume exactly one.
- Barcode symbologies come from Vision (`VNBarcodeSymbology`); request only what you parse.
- `ImageAnalysisInteraction` is a `UIInteraction` added to a `UIImageView` (or any view, setting `contentsRect` via delegate if the image isn't aspect-fit). Analysis must be redone when the image changes; reset `analysis = nil` first.
- `ImageAnalyzer` is expensive; reuse one instance and cancel/ignore results for images no longer on screen.
- The document camera returns `VNDocumentCameraScan` pages as full-resolution `UIImage`s; memory spikes with many pages. Process and downsample page by page.
- Main Thread Checker will flag UI work done in Vision completion handlers.

## Snippet

```swift
struct Scanner: UIViewControllerRepresentable {
    var onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                           qualityLevel: .balanced,
                                           recognizesMultipleItems: false,
                                           isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        return vc
    }
    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {
        if !vc.isScanning { try? vc.startScanning() }
    }
    static func dismantleUIViewController(_ vc: DataScannerViewController, coordinator: Coordinator) {
        vc.stopScanning()
    }
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ scanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .barcode(let code) = item, let value = code.payloadStringValue { onCode(value) }
        }
    }
}
// Present only when DataScannerViewController.isSupported && DataScannerViewController.isAvailable
```

iOS 18 Vision (still images):

```swift
var request = RecognizeTextRequest()
request.recognitionLevel = .accurate
request.usesLanguageCorrection = true
let observations = try await request.perform(on: cgImage)
let text = observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
```

## Testing/debugging

- Test on a physical device in varied light, angles, and with damaged/small codes.
- Revoke camera permission mid-use (`Settings`) to exercise `becameUnavailableWithError`.
- Profile document scanning with many pages in the Allocations instrument.
- Test non-Latin languages you claim to support.
