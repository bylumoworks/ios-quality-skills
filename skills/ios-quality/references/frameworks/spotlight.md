# Spotlight Search (Core Spotlight, NSUserActivity, App Entities)

Purpose: make the app's content findable from system search and route taps straight to it.

Min iOS: 9 (Core Spotlight, searchable `NSUserActivity`). `CSSearchQuery` in-app: 10. `IndexedEntity` / `indexAppEntities`: 18.

Apple docs: [Core Spotlight](https://developer.apple.com/documentation/corespotlight) · [App Intents](https://developer.apple.com/documentation/appintents)

## Three ways to index

- Core Spotlight (`CSSearchableItem` + `CSSearchableItemAttributeSet` + `CSSearchableIndex`): index anything, any time (on save, sync, migration). Private to the device.
- `NSUserActivity` with `isEligibleForSearch` / `isEligibleForPrediction`: created as the user views content; feeds Siri suggestions and Handoff. Only an activity marked `isEligibleForPublicIndexing` can contribute to Apple's server-side index (requires matching web content).
- App Entities (iOS 18): `IndexedEntity` conformance + `CSSearchableIndex.default().indexAppEntities(...)` connects Spotlight results to App Intents and Apple Intelligence. Prefer for new apps already modeling `AppEntity`.

Use Core Spotlight + user activity together, linking them by setting the activity's `contentAttributeSet.relatedUniqueIdentifier` to the item's `uniqueIdentifier`; this de-duplicates and improves ranking.

## Checklist

- [ ] Every attribute set has `displayName` (or `title`); items without one may never appear.
- [ ] Use `CSSearchableItemAttributeSet(contentType: .content)` (a `UTType`) or a more specific type.
- [ ] Stable `uniqueIdentifier` (your model ID) and a `domainIdentifier` per category/account so you can delete in bulk.
- [ ] Thumbnails: `thumbnailData` or `thumbnailURL` (local file), plus `darkThumbnailURL` if useful.
- [ ] Add `keywords`, `contentDescription`, dates; don't stuff keywords.
- [ ] Keep the index in sync: re-index on edit, `deleteSearchableItems(withIdentifiers:)` on delete, `deleteSearchableItems(withDomainIdentifiers:)` on sign-out, `deleteAllSearchableItems()` on account removal.
- [ ] Handle taps: SwiftUI `.onContinueUserActivity(CSSearchableItemActionType) { activity in ... }`; UIKit `scene(_:continue:)` plus `connectionOptions.userActivities` for cold launch. ID is in `userInfo[CSSearchableItemActivityIdentifier]`.
- [ ] Optional search continuation: Info.plist `CoreSpotlightContinuation = YES`, handle `CSQueryContinuationActionType`, read `userInfo[CSSearchQueryString]` and open your search UI.
- [ ] Index in batches off the main thread; for large sets use `beginBatch`/`endBatch(withClientState:)` and store the client state to resume.
- [ ] Don't index sensitive content the user wouldn't want in system search (or make it opt-in).

## Gotchas

- `CSSearchableItem.expirationDate` defaults to 1 month (per the `CSSearchableItem` header); long-lived content silently disappears unless you set a far-future date or re-index periodically.
- `indexSearchableItems` takes `[CSSearchableItem]`, not identifiers (the book's sample confuses them). Same for `uniqueIdentifier` vs `domainIdentifier`: uniqueIdentifier is per item, domainIdentifier groups items.
- Indexing is asynchronous and errors are easy to ignore; always check the completion error / `try await`.
- A user activity must stay strongly referenced (assign to a view controller's `userActivity` or use SwiftUI `.userActivity(_:element:_:)`) or it won't be indexed.
- Data protection: items indexed from files with complete protection may not show while locked; use a named index with an appropriate protection class (`CSSearchableIndex(name:protectionClass:)`) if needed.
- After an app reinstall the index is gone; implement a Core Spotlight Delegate extension (`CSIndexExtensionRequestHandler`) or re-index on first launch so the system can ask you to rebuild.
- Spotlight in the simulator can be slow to reflect changes; verify on device.

## Snippet

```swift
func index(_ note: Note) async throws {
    let attrs = CSSearchableItemAttributeSet(contentType: .content)
    attrs.displayName = note.title
    attrs.contentDescription = note.preview
    attrs.keywords = note.tags
    attrs.thumbnailData = note.thumbnailPNG
    let item = CSSearchableItem(uniqueIdentifier: note.id.uuidString,
                                domainIdentifier: "notes",
                                attributeSet: attrs)
    item.expirationDate = .distantFuture
    try await CSSearchableIndex.default().indexSearchableItems([item])
}

// SwiftUI routing
.onContinueUserActivity(CSSearchableItemActionType) { activity in
    if let id = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String {
        router.open(noteID: id)
    }
}
```

## Testing/debugging

- On device: Settings > Developer > Core Spotlight Testing (verify exact label) lets you inspect/reindex app items.
- Swipe down on Home Screen and search for a title you just indexed; tap it with the app killed to test cold-launch routing.
- Log the error from every index/delete call.
- Delete an item and search again to confirm it is gone.
