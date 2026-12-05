# SwiftData

Purpose: persist the app's model objects with Swift macros, observe them from SwiftUI, and optionally sync them through CloudKit.
Min iOS: SwiftData 17; `#Index`, `#Unique`, history (`fetchHistory`), `erase()` 18; `@Query(…sectionBy:)` / `SectionedResults`, `ResultsObserver`, `HistoryObserver` 27. Checked against the iOS 27.2 SDK `SwiftData.swiftinterface` (Dec 2026); snippets typecheck with Swift 6.4.

Apple docs: [SwiftData](https://developer.apple.com/documentation/swiftdata) · CloudKit rules: `cloudkit.md` · Widgets: `widgetkit.md`

## Checklist

- [ ] Every model lives inside a `VersionedSchema` from the first release, and the container is built with a `SchemaMigrationPlan`.
- [ ] No schema that has shipped is edited in place. Any change to stored properties, relationships, `#Unique`, or delete rules adds a new schema version.
- [ ] Each new version has a migration stage: `.lightweight` when SwiftData can infer it, `.custom` when data has to be transformed or deduplicated.
- [ ] CloudKit-synced models: every property optional or defaulted, every relationship optional, no `@Attribute(.unique)` / `#Unique`.
- [ ] Predicates are tested against a real (in-memory) store, not just compiled.
- [ ] App and extensions open the same store through the App Group (`groupContainer: .identifier(…)`), with the same schema and migration plan; extensions that only read use `allowsSave: false`.
- [ ] Background work uses a `@ModelActor` (or its own `ModelContext`), and passes `PersistentIdentifier`s, never model objects, between contexts.
- [ ] There is an upgrade test that opens a fixture store created by the previous released version.
- [ ] Debug/preview code uses `isStoredInMemoryOnly: true`; nothing deletes the real store to "fix" a migration error.

## Models

```swift
import SwiftData

@Model final class Trip {
    var name: String = ""
    var startDate: Date?
    var statusRaw: String = "planned"                 // store enums as raw values (see predicates)
    @Relationship(deleteRule: .cascade, inverse: \Stop.trip) var stops: [Stop]? = []
    @Transient var isExpanded = false                  // not stored
    init(name: String) { self.name = name }
}
```
- DO give every stored property a default, even outside CloudKit, because new versions can then add properties as lightweight migrations and old rows get a value.
- DO declare inverses explicitly on one side; set delete rules on purpose (`.cascade` for owned children, `.nullify` for references, `.deny` to block deletes).
- DON'T keep computed properties or helpers inside predicates or sort descriptors; only stored properties are queryable.
- `@Attribute(.externalStorage)` for large blobs (images), `.preserveValueOnDeletion` for values history consumers need after delete (iOS 18).
- `#Index<Trip>([\.startDate], [\.statusRaw, \.startDate])` (iOS 18) for properties you filter or sort large sets by. `#Unique<Trip>([\.name])` (iOS 18) declares uniqueness over one or more properties; inserting a duplicate *updates* the existing row (upsert) instead of failing (**verify** the upsert behavior for your case with a test). Both macros need `@available(iOS 18, *)` handling when the deployment target is 17.

## Versioned schemas: never edit a shipped schema

The store on users' devices was written with the shipped model. If you change that model in place, SwiftData sees a schema with no matching version and either fails to open the store or guesses a migration you never tested. Freeze each shipped version as a namespace and add the next one beside it.

```swift
enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Note.self] }
    @Model final class Note {
        var title: String = ""
        var body: String = ""
        var createdAt: Date = Date.now
        init(title: String, body: String) { self.title = title; self.body = body }
    }
}

enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [Note.self, Folder.self] }
    @Model final class Note {
        var title: String = ""
        var body: String = ""
        var createdAt: Date = Date.now
        var isPinned: Bool = false                       // added with a default: lightweight
        var folder: Folder?                              // added optional relationship: lightweight
        init(title: String, body: String) { self.title = title; self.body = body }
    }
    @Model final class Folder {
        var name: String = ""
        @Relationship(deleteRule: .nullify, inverse: \Note.folder) var notes: [Note]? = []
        init(name: String) { self.name = name }
    }
}

enum SchemaV3: VersionedSchema {                         // iOS 18+ because of #Index / #Unique
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [Note.self, Folder.self] }
    @Model final class Note {
        #Index<Note>([\.createdAt], [\.isPinned, \.createdAt])
        var title: String = ""
        @Attribute(originalName: "body") var text: String = ""   // rename keeps the stored data
        var createdAt: Date = Date.now
        var isPinned: Bool = false
        var folder: Folder?
        init(title: String, text: String) { self.title = title; self.text = text }
    }
    @Model final class Folder {
        #Unique<Folder>([\.name])                        // new constraint: existing duplicates must go first
        var name: String = ""
        @Relationship(deleteRule: .nullify, inverse: \Note.folder) var notes: [Note]? = []
        init(name: String) { self.name = name }
    }
}

typealias Note = SchemaV3.Note                           // the app only ever names the current version
typealias Folder = SchemaV3.Folder
```

Migration plan, with one lightweight and one custom stage:
```swift
enum NotesMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] { [v1ToV2, v2ToV3] }

    static let v1ToV2 = MigrationStage.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)

    static let v2ToV3 = MigrationStage.custom(
        fromVersion: SchemaV2.self, toVersion: SchemaV3.self,
        willMigrate: { context in
            // Runs on the OLD schema: merge duplicate folder names before #Unique applies.
            let folders = try context.fetch(FetchDescriptor<SchemaV2.Folder>(sortBy: [SortDescriptor(\.name)]))
            var keep: [String: SchemaV2.Folder] = [:]
            for folder in folders {
                if let survivor = keep[folder.name] {
                    for note in folder.notes ?? [] { note.folder = survivor }
                    context.delete(folder)
                } else { keep[folder.name] = folder }
            }
            try context.save()
        },
        didMigrate: nil)                                 // runs on the NEW schema: backfill derived values here
}

let schema = Schema(versionedSchema: SchemaV3.self)
let container = try ModelContainer(for: schema, migrationPlan: NotesMigrationPlan.self,
                                   configurations: ModelConfiguration(schema: schema))
```

| Change | Stage |
|---|---|
| Add a property with a default, add an optional property or relationship, remove a property, add an index | `.lightweight` |
| Rename a property or model (`@Attribute(originalName:)`, `@Relationship(originalName:)`) | `.lightweight` |
| Add `#Unique` / `.unique` where duplicates may exist, split or merge properties, change a type, fill a new required value from old data | `.custom` (fix data in `willMigrate` on the old models, or backfill in `didMigrate` on the new ones) |

- DO list every shipped version in `schemas`, in order, and keep a stage for each step. Users skip versions; SwiftData walks the chain.
- DON'T reference the current typealiases (`Note`) inside a stage. Use the versioned types (`SchemaV2.Folder`), because the typealias moves with the next release.
- DON'T fetch the new models in `willMigrate` or the old ones in `didMigrate`; each closure sees only its own schema.
- DO keep custom stages idempotent and fast; they run during container creation, which is usually at launch. Show progress UI if a migration can take seconds.
- DON'T catch a migration error by deleting the store. Log it, keep the file, and show a recoverable error; deleting is data loss.

## CloudKit-compatible models

Rules (also in `cloudkit.md`): every stored property optional or defaulted; every relationship optional (`[Child]? = []`, `Parent?`); no `@Attribute(.unique)` and no `#Unique`; no `.deny` delete rule (**verify**). The container syncs with `cloudKitDatabase: .automatic` (uses the first iCloud container in the entitlements) or `.private("iCloud.com.example.app")`.
- DO deploy the CloudKit schema to Production before shipping; TestFlight and App Store builds use Production (see `verification.md` section 5).
- DO handle duplicates yourself (sync can create two rows for the same logical item). Give items a stable `id: UUID` property and merge on it after sync.
- CloudKit schema changes are additive in Production: you can add fields, not rename or delete them. A rename via `originalName` is local only, so prefer adding a new property and migrating values in a custom stage.
- Turn sync off in tests and previews: `cloudKitDatabase: .none`.

## Predicates: compile is not the same as run

`#Predicate` builds an expression that SwiftData translates to SQL. Many expressions compile but fail or behave differently at fetch time.

```swift
let status = "active"                                   // capture plain local values
let byStatus = #Predicate<Trip> { $0.statusRaw == status }
let bySearch = #Predicate<Trip> { $0.name.localizedStandardContains(search) }
let upcoming = #Predicate<Trip> { trip in
    if let start = trip.startDate { start > cutoff } else { false }
}
let hasStops = #Predicate<Trip> { $0.stops?.isEmpty == false }
```
- DO capture values in local constants before the predicate; referencing `self.filter.status` or a model instance's properties inside the closure often fails to compile or translate.
- DO compare enums via a stored raw value; enum cases and enum-typed properties inside predicates are a common runtime failure (**verify** on your SDK if you rely on it).
- DO handle optionals explicitly (`if let … else`, `?? default`, `?.isEmpty == false`). Force unwraps don't translate.
- DON'T call your own functions, computed properties or most `String` methods; stick to comparisons, `contains`, `localizedStandardContains`, `starts(with:)`, `isEmpty`, and boolean logic.
- DO test every predicate with a fetch against an in-memory container holding rows that should and shouldn't match. That's the only proof it runs.
- Large result sets: set `fetchLimit` / `fetchOffset` on `FetchDescriptor`, and `propertiesToFetch` / `relationshipKeyPathsForPrefetching` where profiling shows a cost.

## App Groups: sharing the store with widgets and extensions

```swift
// App: reads and writes
let config = ModelConfiguration(schema: schema, groupContainer: .identifier("group.com.example.notes"))

// Widget / read-only extension: same file, no writes, no sync
let readOnly = ModelConfiguration(schema: schema, allowsSave: false,
                                  groupContainer: .identifier("group.com.example.notes"),
                                  cloudKitDatabase: .none)
let container = try ModelContainer(for: schema, migrationPlan: NotesMigrationPlan.self, configurations: readOnly)
```
- DO add the App Group capability to the app *and* each extension target, with the same identifier; verify it in the signed product (`codesign -d --entitlements -`, see `verification.md` section 3).
- DO compile the versioned schemas and migration plan into a shared framework or package used by every target. An extension with an older schema copy can't open a store migrated by the app, or worse, migrates it.
- DO let only one process own migration and sync. In practice: the app migrates at launch; extensions use `allowsSave: false` and `cloudKitDatabase: .none`. If an extension must write (interactive widget, share extension), keep writes small, save immediately, and expect the app's context to see them only after it refetches. (**verify** that extensions opening an un-migrated store behave as you expect: test by updating the app without launching it, then opening the widget.)
- After the app writes, call `WidgetCenter.shared.reloadTimelines(ofKind:)` so widgets refetch.
- `.automatic` group container picks the first App Group in the entitlements; name it explicitly so adding a second group later doesn't move the store.

## Background work with `@ModelActor`

```swift
@ModelActor
actor NoteImporter {
    func importNotes(_ drafts: [(title: String, text: String)]) throws -> [PersistentIdentifier] {
        let notes = drafts.map { Note(title: $0.title, text: $0.text) }
        notes.forEach { modelContext.insert($0) }
        try modelContext.save()                      // IDs are temporary until saved
        return notes.map(\.persistentModelID)
    }
}

@MainActor func runImport(container: ModelContainer) async throws {
    let importer = NoteImporter(modelContainer: container)
    let ids = try await importer.importNotes(drafts)
    let notes = ids.compactMap { container.mainContext.model(for: $0) as? Note }
}
```
- Model objects are bound to their context and aren't `Sendable`. Pass `PersistentIdentifier` (Sendable) across actors and re-fetch on the other side.
- DO save in batches for large imports (every few hundred inserts) to bound memory, and check `Task.isCancelled` between batches.
- `@Query` views update after the background context saves; no manual refresh needed for the main context in normal setups. For other observers, use `ModelContext.didSave` notifications, or history (`fetchHistory`, iOS 18; `HistoryObserver`, iOS 27).
- Undo: `.modelContainer(for:isUndoEnabled: true)` wires the main context to the window's undo manager (see `ux-patterns.md` section 10). Background contexts don't register undo.

## Testing

**Unit tests**: build a container with `ModelConfiguration(isStoredInMemoryOnly: true)` per test (fresh state, parallel-safe), insert fixtures, fetch with the real predicates and sort descriptors.

**Upgrade test from a fixture store** (the check that catches "works on fresh install, crashes for every existing user"):
1. Check out the previous release tag, run the app in the simulator, create representative data (including edge cases: duplicate names, empty strings, nil optionals, many rows).
2. Copy the store files out of the container: `xcrun simctl get_app_container booted <bundle id> data` (or the App Group container), then `Library/Application Support/default.store` plus its `-wal` and `-shm` files. Copy all three, or the newest writes are missing.
3. Add them to the test bundle as a folder resource (`Notes-v2/`), and never regenerate them from the current code.
4. In the test, copy the folder to a temporary directory and open it with the current schema and migration plan:

```swift
final class TestBundleMarker {}                     // any class in the test target locates its bundle

@Test func upgradesV2FixtureStore() throws {
    let bundle = Bundle(for: TestBundleMarker.self)
    let fixtures = try #require(bundle.url(forResource: "Notes-v2", withExtension: nil))
    let tmp = URL.temporaryDirectory.appending(path: UUID().uuidString)
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    for file in try FileManager.default.contentsOfDirectory(at: fixtures, includingPropertiesForKeys: nil) {
        try FileManager.default.copyItem(at: file, to: tmp.appending(path: file.lastPathComponent))
    }
    let schema = Schema(versionedSchema: SchemaV3.self)
    let config = ModelConfiguration(schema: schema, url: tmp.appending(path: "default.store"))
    let container = try ModelContainer(for: schema, migrationPlan: NotesMigrationPlan.self, configurations: config)
    let context = ModelContext(container)

    #expect(try context.fetchCount(FetchDescriptor<Note>()) == 42)          // nothing lost
    let folders = try context.fetch(FetchDescriptor<Folder>())
    #expect(Set(folders.map(\.name)).count == folders.count)                // dedupe worked
}
```
- Keep one fixture per shipped schema version (V1, V2, …) and test each one up to the current version.
- Then do the real in-place upgrade on a device or simulator (install the previous build, add data, install the new build over it), as described in `verification.md` section 6. The fixture test is unit-tier evidence; the in-place upgrade is device/simulator-tier.
- Test the widget/extension path too: upgrade the app, open the widget before launching the app.
