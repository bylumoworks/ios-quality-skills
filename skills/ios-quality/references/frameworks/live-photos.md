# Live Photos

Purpose: pick, display, play, and save Live Photos as Live Photos (still + paired video), not as flattened images.
Min iOS: `PHLivePhoto`/`PHLivePhotoView` 9.1; `PHPickerViewController` 14; SwiftUI `PhotosPicker` 16.

Apple docs: [PhotoKit](https://developer.apple.com/documentation/photokit) · [PhotosUI](https://developer.apple.com/documentation/photosui) · [HIG: Live Photos](https://developer.apple.com/design/human-interface-guidelines/live-photos)

## Checklist

- [ ] If a user picks a Live Photo, show it as one (`PHLivePhotoView`), not as a static `UIImage`.
- [ ] Pick with the out-of-process picker: `PhotosPicker(selection:matching: .livePhotos)` (SwiftUI) or `PHPickerViewController` with `filter = .livePhotos` (UIKit). No photo library permission needed.
- [ ] Load: SwiftUI `try await item.loadTransferable(type: PHLivePhoto.self)` (PhotosUI provides the `Transferable` conformance, iOS 16+), UIKit `itemProvider.canLoadObject(ofClass: PHLivePhoto.self)` then `loadObject(ofClass:)`.
- [ ] Wrap `PHLivePhotoView` in `UIViewRepresentable` for SwiftUI (no native SwiftUI view as of the iOS 27 SDK). Use a Coordinator as `PHLivePhotoViewDelegate` if you need playback callbacks.
- [ ] Add the LIVE badge: `PHLivePhotoView.livePhotoBadgeImage(options: .overContent)` as an overlay (top-leading).
- [ ] Play a short hint when it appears (`startPlayback(with: .hint)`), full playback on long-press (built in via `playbackGestureRecognizer`).
- [ ] Set `contentMode` (`.scaleAspectFit`/`.scaleAspectFill`) and clip; the view doesn't size itself to the photo.
- [ ] For library-backed workflows (PhotoKit access granted): `PHImageManager.default().requestLivePhoto(for:targetSize:contentMode:options:)` with `isNetworkAccessAllowed = true` and a progress handler.
- [ ] Export or upload raw parts with `PHAssetResource.assetResources(for:)` + `PHAssetResourceManager.default().requestData/writeData`, using the `.photo` and `.pairedVideo` resources.

## Gotchas

- Loading callbacks arrive off the main thread; update UI on the main actor.
- iCloud Photos: originals may not be on device. Without `isNetworkAccessAllowed = true` requests fail or return degraded results. Show progress.
- `requestLivePhoto` can call back more than once (degraded first, then full). Check `PHImageResultIsDegradedKey` if it matters.
- Flattening happens silently if you load `UIImage`/`Data` instead of `PHLivePhoto`. Decide explicitly.
- Saving a Live Photo needs both the still and the paired video from the same capture (matching content identifier metadata). Use `PHAssetCreationRequest.forAsset()` and `addResource(with: .photo ...)` + `addResource(with: .pairedVideo ...)`; requires add-only photo permission (`NSPhotoLibraryAddUsageDescription`).
- Capturing: `AVCapturePhotoOutput.isLivePhotoCaptureEnabled` and `livePhotoMovieFileURL` per capture; this is camera work, not PhotoKit.
- `kUTTypeLivePhoto`/`kUTTypeImage` are deprecated; use `UTType.livePhoto`/`.image` (e.g. with `UIImagePickerController.mediaTypes`).
- `PHLivePhotoBadgeOptions.liveOff` shows the "off" badge variant; use it if your UI disables playback.
- LivePhotosKit JS exists for the web; irrelevant to an iOS app except for a companion site.

## Snippet

```swift
import PhotosUI
import SwiftUI

struct LivePhotoPickerView: View {
    @State private var item: PhotosPickerItem?
    @State private var livePhoto: PHLivePhoto?

    var body: some View {
        VStack {
            if let livePhoto {
                LivePhotoView(livePhoto: livePhoto)
                    .aspectRatio(livePhoto.size, contentMode: .fit)
                    .overlay(alignment: .topLeading) {
                        Image(uiImage: PHLivePhotoView.livePhotoBadgeImage(options: .overContent)).padding(8)
                    }
            }
            PhotosPicker("Choose Live Photo", selection: $item, matching: .livePhotos)
        }
        .task(id: item) {
            livePhoto = try? await item?.loadTransferable(type: PHLivePhoto.self)
        }
    }
}

struct LivePhotoView: UIViewRepresentable {
    let livePhoto: PHLivePhoto
    func makeUIView(context: Context) -> PHLivePhotoView {
        let view = PHLivePhotoView()
        view.contentMode = .scaleAspectFit
        return view
    }
    func updateUIView(_ view: PHLivePhotoView, context: Context) {
        guard view.livePhoto !== livePhoto else { return }
        view.livePhoto = livePhoto
        view.startPlayback(with: .hint)
    }
}
```

## Testing/debugging

- Simulator Photos has no Live Photos by default; AirDrop or drag one in from a Mac (keep the paired .mov + .heic/.jpg; verify it imports as Live), or test on device.
- Test with an iCloud-optimized library (originals not downloaded) and in Airplane Mode.
- Verify badge, hint playback, and long-press playback; verify VoiceOver labels the image.
