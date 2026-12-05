# Machine Learning (on-device)

Purpose: pick the right Apple ML framework for a feature and avoid the classic integration bugs (threads, coordinates, permissions, availability).
Min iOS: Core ML 11, Vision 11, Natural Language 12, Sound Analysis 13 (built-in classifier 15), Speech 10; Vision Swift API 18; Foundation Models / SpeechAnalyzer 26; Foundation Models `LanguageModel` protocol and Private Cloud Compute model 27. Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [Foundation Models](https://developer.apple.com/documentation/foundationmodels) · [Core ML](https://developer.apple.com/documentation/coreml) · [Vision](https://developer.apple.com/documentation/vision) · [HIG: Machine learning](https://developer.apple.com/design/human-interface-guidelines/machine-learning)

## Pick the framework

| Feature | Use |
|---|---|
| Summarize, extract, classify, rewrite, generate text; structured output; tool calling | **Foundation Models** (iOS 26, Apple Intelligence devices) |
| Text in images, barcodes, faces, body/hand pose, saliency, document detection, person segmentation | **Vision** (Swift API on iOS 18+) |
| Language ID, tokenization, named entities, lemmas, embeddings, sentiment | **Natural Language** |
| Speech to text | **Speech**: `SpeechAnalyzer` + `SpeechTranscriber` (iOS 26), `SFSpeechRecognizer` on older OS |
| Identify sounds (300+ built-in classes) | **Sound Analysis** |
| Your own trained model | **Core ML** (train with Create ML app/framework or convert with coremltools). iOS 27 also ships a **Core AI** framework for bring-your-own models; its public Swift surface in the 27.2 SDK is a near-empty module, so treat it as **verify** and stay on Core ML until the docs settle |
| A larger model than on-device, same API | **Foundation Models** `PrivateCloudComputeLanguageModel` (iOS 27); quota and pricing terms **verify** |
| Translation | **Translation** framework (`.translationTask`, iOS 18) |

## Checklist

- [ ] Prefer on-device for privacy, latency, offline. Only go server-side when quality demands it, and disclose it.
- [ ] Check availability before showing the feature (Foundation Models availability, `SFSpeechRecognizer.isAvailable`, supported languages).
- [ ] Add usage strings: `NSSpeechRecognitionUsageDescription` + `NSMicrophoneUsageDescription` for live speech; `NSCameraUsageDescription` for camera input.
- [ ] Run ML work off the main actor; capture any UI geometry you need **before** dispatching; publish results back on the main actor.
- [ ] Convert Vision coordinates correctly (normalized, lower-left origin) to the displayed image rect.
- [ ] Use confidence thresholds and handle "no result" in the UI.
- [ ] Ship the feature as an enhancement; don't force ML into flows where a deterministic solution is better.
- [ ] Core ML: load models once, reuse; pick `MLModelConfiguration.computeUnits` deliberately; test cold-load time.

## Gotchas

- **Vision coordinates**: `boundingBox` is normalized 0...1 with origin at the **bottom-left**. Convert with `VNImageRectForNormalizedRect(box, Int(w), Int(h))` using the size of the image *as displayed* (aspect-fit rect within the view), not the pixel size, then flip y for UIKit/SwiftUI (`y = h - rect.maxY`). Swift API: `NormalizedRect` has conversion helpers (`toImageCoordinates(_:origin:)`; `origin` defaults to `.lowerLeft`, pass `.upperLeft` for UIKit/SwiftUI).
- Vision completion handlers (classic API) run on the queue that performed the request; never touch views there. Don't read `imageView.bounds` inside the handler.
- Image orientation: pass the correct `CGImagePropertyOrientation` (from `UIImage.imageOrientation`) or results are rotated/missing.
- Classic `VNImageRequestHandler.perform(_:)` is synchronous and throws; call it from a background task.
- Speech: some locales recognize on Apple's servers (check `supportsOnDeviceRecognition`; set `requiresOnDeviceRecognition` if privacy requires). Live microphone recognition needs a real device. On completion or error: stop the `AVAudioEngine`, remove the input tap, `endAudio()` the request, or the next session fails.
- `SFSpeechRecognizer` has per-device/per-day limits and ~1 minute per request on server recognition (verify); `SpeechAnalyzer` is the long-form on-device successor.
- Sound Analysis: `SNClassifySoundRequest(classifierIdentifier: .version1)`, stream with `SNAudioStreamAnalyzer`, files with `SNAudioFileAnalyzer`; observers get results off the main thread. Display names: don't depend on the undocumented localization table the book mentions.
- Natural Language: `NLLanguageRecognizer` needs enough text; call `reset()` between inputs; constrain with `languageConstraints`/`languageHints` when you know the candidates. Display names via `Locale.current.localizedString(forIdentifier:)`.
- Built-in Vision animal recognizer is limited (cats and dogs). Don't promise more.

## Modern options (iOS 18 / 26)

**Foundation Models (iOS 26)**: on-device ~3B-parameter LLM behind Apple Intelligence.
- Gate on `SystemLanguageModel.default.availability` (`.available` vs `.unavailable(reason)`: device not eligible, Apple Intelligence off, model not ready). Hide or degrade the feature otherwise.
- `LanguageModelSession(instructions:)`, `try await session.respond(to:)`; `streamResponse` for incremental UI.
- Guided generation: `@Generable` structs with `@Guide` descriptions, `respond(to:generating:)` returns typed values. Far more reliable than parsing JSON text.
- Tools: conform to `Tool` to let the model call your code.
- Limits: small context window (about 4K tokens, verify; read `SystemLanguageModel.default.contextSize` and `tokenCount(for:)` (iOS 26.4) instead of hard-coding), not a world-knowledge or math engine; good at summarization, extraction, classification, short generation. Handle `guardrailViolation` and context-overflow errors. Not available in the Simulator unless the host Mac supports Apple Intelligence (verify).
- Sessions keep transcript state; one session per conversation, and don't send concurrent requests to one session.
- iOS 27: `LanguageModel` is now a protocol (`SystemLanguageModel` conforms), and `LanguageModelSession(model: some LanguageModel, tools:instructions:)` takes any conforming model: the on-device model, `PrivateCloudComputeLanguageModel` (check its `availability` and `quotaUsage` before relying on it), or a third-party model that implements the protocol. Write session code against the protocol so you can switch models without touching call sites, and disclose to users when a request leaves the device.
- Also new in 27 (confirmed in the SDK): `DynamicProfile`, a `Usage` type for token accounting, and Vision-backed tools `OCRTool` / `BarcodeReaderTool`. Check signatures in the interface before use. Background Neural Engine inference reportedly needs a continued-processing inference entitlement (**verify** the key).

```swift
import FoundationModels

@Generable struct TripTags {
    @Guide(description: "Up to 3 short lowercase tags") var tags: [String]
}

func tags(for note: String) async throws -> [String] {
    guard case .available = SystemLanguageModel.default.availability else { return [] }
    let session = LanguageModelSession(instructions: "You tag travel notes.")
    return try await session.respond(to: note, generating: TripTags.self).content.tags
}
```

**Vision Swift API (iOS 18)**: struct requests with async `perform(on:)`, e.g. `RecognizeTextRequest`, `DetectFaceRectanglesRequest`, `DetectBarcodesRequest`; observations are Sendable value types. Prefer it over `VN*` classes in new code targeting iOS 18+. iOS 26 adds document structure recognition (`RecognizeDocumentsRequest`).

```swift
import Vision
func lines(in image: CGImage) async throws -> [String] {
    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    let observations = try await request.perform(on: image)
    return observations.compactMap { $0.topCandidates(1).first?.string }
}
```

Also worth knowing: Core ML `MLTensor` (iOS 18) for tensor math around models; Create ML Components for custom pipelines; Image Playground / Writing Tools for system UI features that need no model code.

## Testing/debugging

- Xcode's Core ML model preview and Performance report (per compute unit latency).
- Instruments: Core ML template; check main-thread hangs during model load.
- Unit test Vision/NL logic with fixed sample images/text; assert coordinate conversion with a known box.
- Foundation Models: Xcode Playgrounds (`#Playground` macro) for prompt iteration; Instruments Foundation Models instrument for token/latency (listed in the Xcode 27 notes). Xcode 27's `Evaluations` framework is aimed at testing prompts and tools (**verify** API). Test the unavailable path explicitly.
- Speech and sound: real device, real noise, multiple locales.
