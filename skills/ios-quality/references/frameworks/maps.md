# Maps (MapKit)

Purpose: show places, search, routes, and Look Around with MapKit; SwiftUI `Map` content builder first, `MKMapView` when you need UIKit-only control.
Min iOS: SwiftUI `Map` content API (Marker, Annotation, `MapCameraPosition`, controls) 17; place detail sheets 18; MapKit address/geocoding (`MKGeocodingRequest`, `MKAddress`): 26.

Apple docs: [MapKit](https://developer.apple.com/documentation/mapkit) · [Core Location](https://developer.apple.com/documentation/corelocation) · [HIG: Maps](https://developer.apple.com/design/human-interface-guidelines/maps)

## Checklist

- [ ] SwiftUI: `Map(position: $position, selection: $selection) { ... }` with `Marker`, `Annotation`, `UserAnnotation`, `MapPolyline`, `MapCircle`/`MapPolygon` in the builder.
- [ ] Use `Marker` for standard balloon pins (cheap, system look); `Annotation` only when you need a custom SwiftUI view.
- [ ] Drive the camera with `@State var position: MapCameraPosition = .automatic` (fits content) or `.userLocation(fallback: .automatic)`, `.region(...)`, `.item(mapItem)`.
- [ ] Selection: bind any `Hashable`; `Marker(item:)` for `MKMapItem`; add `.tag(_:)` when markers represent mixed or non-Hashable models.
- [ ] Style: `.mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .including([.parking]), showsTraffic: false))`, `.imagery`, `.hybrid`. Filter POIs instead of hand-placing markers for categories MapKit already knows.
- [ ] Controls: `.mapControls { MapUserLocationButton(); MapCompass(); MapScaleView(); MapPitchToggle() }`. They are views; place them elsewhere with `.mapScope(_:)` + `@Namespace` if needed.
- [ ] Search: `MKLocalSearch.Request` with `naturalLanguageQuery`, `resultTypes`, `region`; `let response = try await MKLocalSearch(request: req).start()`. Use `MKLocalSearchCompleter` for type-ahead.
- [ ] Routes: `MKDirections(request:)` `.calculate()` (async), render `MapPolyline(route)` with a stroke.
- [ ] Look Around: `MKLookAroundSceneRequest(mapItem:)`, `try await request.scene` (nil when unavailable), show `LookAroundPreview(initialScene:)` sized by its frame.
- [ ] User location: `NSLocationWhenInUseUsageDescription` + request authorization (`CLLocationManager.requestWhenInUseAuthorization()` or `CLServiceSession(authorization: .whenInUse)` iOS 18) before relying on `UserAnnotation` / `.userLocation`.
- [ ] Keep the Apple Maps logo and Legal link visible (App Review). Don't cover them with overlays.
- [ ] Observe camera with `.onMapCameraChange(frequency: .onEnd) { context in }` to trigger region-based fetches; debounce.

## Gotchas

- **App Review**: hiding or covering the Apple logo/legal attribution can get you rejected. For maps larger than ~200×100 pt, leave roughly 7 pt horizontal and 10 pt vertical clearance around them; use `.safeAreaPadding`/`.contentMargins` to push them above your bottom sheets/overlays rather than drawing over them.
- Hundreds of `Annotation` views are slow (each is a live SwiftUI view). Use `Marker`, cluster in UIKit (`MKMapView` with `clusteringIdentifier`), or limit to the visible region.
- `MKLocalSearch` is rate-limited; don't search on every keystroke (use the completer, then search on selection).
- `MKLookAroundSceneRequest.scene` returns nil for places without coverage; hide the preview instead of showing an empty box.
- `Map` selection of system POIs: use `MapFeature` selection (`Map(selection: $feature)` with a `MapFeature?`, iOS 17; `MapSelection` to mix your own tags with features, iOS 18) or disable it with `.mapFeatureSelectionDisabled { _ in true }` (iOS 17) if taps shouldn't select POIs.
- Old SwiftUI API `Map(coordinateRegion:annotationItems:)` with `MapAnnotation`/`MapMarker`/`MapPin` is deprecated since iOS 17. Don't generate it.
- iOS 26 reshapes geocoding and addresses (`MKGeocodingRequest`/`MKReverseGeocodingRequest`, `MKAddress`, `MKMapItem.location`; `CLGeocoder` and `MKPlacemark` usage deprecated). Prefer them on iOS 26+ targets.
- UIKit `MKMapView`: reuse annotation views via `register(_:forAnnotationViewWithReuseIdentifier:)` and `dequeueReusableAnnotationView(withIdentifier:for:)`; set `preferredConfiguration = MKStandardMapConfiguration(emphasisStyle: .muted)` for muted style.
- MapKit for SwiftUI requires the map to have a frame; inside a `ScrollView` give it an explicit height.
- Opening directions in Apple Maps: `mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])`.

## Snippet

```swift
import MapKit
import SwiftUI

struct CoffeeMap: View {
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var results: [MKMapItem] = []
    @State private var selection: MKMapItem?
    @State private var scene: MKLookAroundScene?

    var body: some View {
        Map(position: $position, selection: $selection) {
            UserAnnotation()
            ForEach(results, id: \.self) { item in Marker(item: item) }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { MapUserLocationButton(); MapCompass(); MapScaleView() }
        .safeAreaInset(edge: .bottom) {
            if let scene { LookAroundPreview(initialScene: scene).frame(height: 140).padding() }
        }
        .onMapCameraChange(frequency: .onEnd) { context in
            Task { await search(in: context.region) }
        }
        .task(id: selection) {
            guard let selection else { scene = nil; return }
            scene = try? await MKLookAroundSceneRequest(mapItem: selection).scene
        }
    }

    private func search(in region: MKCoordinateRegion) async {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "coffee"
        request.resultTypes = .pointOfInterest
        request.region = region
        results = (try? await MKLocalSearch(request: request).start().mapItems) ?? []
    }
}
```

## Testing/debugging

- Simulator: Features → Location (custom location, City Run, Freeway Drive) or a GPX file in the scheme to simulate location.
- Test denied/limited location authorization: the map must still work with `.automatic` fallback.
- Check logo/legal visibility with every bottom sheet detent and on small devices.
- Test offline and slow network (Network Link Conditioner): search failures should show a message, not an empty map.
- Look Around coverage varies by region; test with a covered city and an uncovered place.
