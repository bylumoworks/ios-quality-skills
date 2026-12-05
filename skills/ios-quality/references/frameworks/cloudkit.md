# CloudKit and CKSyncEngine

Purpose: sync a user's data across their devices (and share it with others) through iCloud, with no server of your own.
Min iOS: CloudKit 8+, async CloudKit APIs 15+, **CKSyncEngine 17+**. Checked against iOS 27.2 SDK (Dec 2026).

Apple docs: [CloudKit](https://developer.apple.com/documentation/cloudkit) · [HIG: iCloud](https://developer.apple.com/design/human-interface-guidelines/icloud)

## Pick the layer first

| Need | Use |
|---|---|
| SwiftData models, private sync only, simple schema | SwiftData + CloudKit (`ModelConfiguration(cloudKitDatabase: .automatic)` / `.private("iCloud.x")`) |
| Core Data, or want sharing / public DB with a managed store | `NSPersistentCloudKitContainer` (sharing iOS 15+) |
| Own store (SQLite, GRDB, files), want control over conflicts and record shape | **CKSyncEngine** |
| Public data feed, server-like queries | Raw CloudKit (`CKDatabase` async APIs, `CKQuery`) on the public DB |

SwiftData/Core Data + CloudKit rules: every attribute optional or defaulted, every relationship optional with an inverse, no unique constraints (`@Attribute(.unique)` breaks CloudKit sync), no ordered relationships (Core Data). SwiftData has no CloudKit sharing (`CKShare`) API as of the iOS 27 SDK; use Core Data (`NSPersistentCloudKitContainer`) or CKSyncEngine when you need sharing.

## Mental model (raw CloudKit)

- `CKContainer` (usually one per app) → databases: **public** (everyone; default zone only), **private** (this user; custom zones), **shared** (others' zones/records this user accepted).
- `CKRecordZone` groups records; custom zones give change tracking, atomic saves, and zone-level sharing. The default zone has none of that.
- `CKRecord` identified by `CKRecord.ID(recordName:zoneID:)`. Make `recordName` your model's stable id (UUID string).
- `CKServerChangeToken`: nil = fetch everything; otherwise "changes since".
- Subscriptions deliver silent pushes (no notification permission needed): prefer `CKDatabaseSubscription` on private and shared DBs, then fetch zone changes. CKSyncEngine sets this up for you.
- Account status: `try await container.accountStatus()` → `.available`, `.noAccount`, `.restricted`, `.couldNotDetermine`, `.temporarilyUnavailable` (user must finish iCloud setup; point them to Settings).

## Checklist

- [ ] Capabilities: iCloud (CloudKit + container), Push Notifications, Background Modes → Remote notifications.
- [ ] Decide the layer (table above); don't hand-roll change tokens + subscriptions on iOS 17+ when CKSyncEngine fits.
- [ ] Create the CKSyncEngine at launch (one per database: private, plus shared if you support sharing). Never the public DB.
- [ ] Restore `stateSerialization` from durable storage when building the configuration; persist every `.stateUpdate`.
- [ ] Create a custom zone on each device (queue `.saveZone`), typically on first run / sign-in. Default zone is not for CKSyncEngine.
- [ ] `recordName` == model id; zone id constant; mapping is one function per model (to/from CKRecord).
- [ ] Persist each record's **system fields** (change tag) and rebuild outgoing records from them.
- [ ] Queue `.saveRecord` / `.deleteRecord` on every local create/edit/delete. Deletes are never inferred.
- [ ] Handle `.accountChange`: sign-in → create zone, queue full upload of local data if appropriate; sign-out / switch → wipe local synced data and saved state, rebuild engine.
- [ ] Handle `failedRecordSaves` (conflicts, missing zone, unknown item) instead of ignoring them.
- [ ] Put personal fields in `record.encryptedValues`.
- [ ] **Deploy schema to Production** in CloudKit Console before shipping (and before TestFlight).
- [ ] Offer a local export; sync is not a backup.
- [ ] Sharing: `CKSharingSupported = YES` in Info.plist and a share-acceptance handler.

## Gotchas

- **Schema deploy.** The Development environment creates record types/fields on first save. Production does not. Ship without "Deploy Schema Changes" and every save fails in production. No app update is needed to fix it, but users are broken until you deploy.
- **TestFlight and App Store builds use Production**; Xcode debug builds use Development. "Works on my phone, broken in TestFlight" is usually an undeployed schema.
- Production schema is additive only: you cannot delete or retype a field once deployed. Name fields carefully; version by adding fields.
- `CKQuery` on a record type needs a queryable index on `recordName` (and sortable/queryable indexes on fields you filter or sort by), set in the Console. Missing index → "field not marked queryable" errors.
- **Encrypted values** can't be used in predicates, sort descriptors, or indexes. Choosing encrypted vs plain for a field is effectively permanent. Assets and references are already handled separately and can't go in `encryptedValues`.
- Building a brand-new `CKRecord` for an existing item (no system fields) causes `.serverRecordChanged` on save. Keep `record.encodeSystemFields(with:)` data (NSKeyedArchiver, `requiringSecureCoding: true`) per item and rebuild with `CKRecord(coder:)`, or keep the last-known CKRecord around.
- Conflict handling: on `.serverRecordChanged`, take `error.serverRecord`, merge your local fields into it, save its system fields, and re-queue. The server is the source of truth; don't blindly overwrite.
- `.zoneNotFound` on send: the zone was deleted (e.g. user cleared iCloud data). Re-queue `.saveZone` and the records. `.unknownItem`: drop stale system fields and re-send as new.
- `fetchedDatabaseChanges` can report your **zone deleted** (user "deleted data" in Settings, or `.encryptedDataReset`). Decide: delete local copy, or re-upload. Don't silently loop.
- CKSyncEngine timing is heuristic (network, battery, activity). Queued changes are not sent instantly. For pull-to-refresh or "Sync now", call `try await engine.fetchChanges()` / `sendChanges()`.
- Not persisting `stateSerialization` = full re-fetch every launch. Persist to a file or your DB (it's `Codable`), not as an afterthought in UserDefaults alongside archived records.
- Raw `CKOperation` defaults to `.utility` QoS, which can be very slow; set `.userInitiated` for user-visible work.
- Use `container.userRecordID()` as a stable per-iCloud-user id if you need one without syncing data. Compare it at launch to detect a silent account switch.
- Observe `.CKAccountChanged` (raw CloudKit). CKSyncEngine surfaces this as `.accountChange`.
- Sharing: hierarchical (share a root record; children use `setParent`) **or** zone sharing (`CKShare(recordZoneID:)`), never both in the same zone. Zone sharing pairs naturally with CKSyncEngine: one zone per shareable thing.
- Shared data lives in the **shared database** of the recipient. Run a second CKSyncEngine on `sharedCloudDatabase` to sync it.
- Share UI: SwiftUI `ShareLink` with an item whose `Transferable` representation is `CKShareTransferRepresentation` (`.existing(_:container:)` or `.prepareShare(container:)`, iOS 16+) or wrap `UICloudSharingController`. Acceptance arrives in `windowScene(_:userDidAcceptCloudKitShareWith:)` (scene delegate; SwiftUI needs an app delegate adaptor that vends a scene delegate), then `container.accept(metadata)`.
- `CKReference(... action: .deleteSelf)` cascades deletes; use parent references deliberately.
- **Seed data duplicates.** Starter content (welcome note, default folders) created independently on each device syncs as N copies. Give seeded items fixed, deterministic IDs (a constant UUID per seed item) so both devices write the same record, or create seed data only when the first fetch shows the zone is empty.
- **Integer primary keys don't sync.** Autoincrement IDs collide across devices. Migrate to UUIDs in a release *before* turning sync on, so the migration and the sync rollout aren't debugged together.
- **Track local changes in the same transaction as the edit** (an outbox/pending table written by the same DB transaction or a trigger), so a crash between "saved locally" and "queued for sync" can't lose a change. Rebuild the engine's pending list from the outbox at launch.
- **Don't echo downloads back up.** Writes applied from `fetchedRecordZoneChanges` must not be enqueued as local changes — mark them (a flag or a separate write path) so the observer that feeds the outbox ignores them.
- **Keystroke saves.** Debounce editor autosave (e.g. 1–2 s idle) before queueing a record save; otherwise every character becomes a pending change and a conflict window.
- **Flush on background.** On `scenePhase == .background`, call `try await engine.sendChanges()` inside a background task assertion so the last edits leave the device before suspension.
- **Respect a purge.** When the user deletes the app's iCloud data (zone deleted / `.purged` reason), don't silently re-upload everything on the next launch; ask, or keep data local-only until they re-enable sync.
- **Ordering.** Manual sort order synced as integer positions conflicts on concurrent reorders; use fractional/lexicographic ranks so one move touches one record.
- **Old app versions in the field.** Clients running an older build will receive records with fields they don't know; ignore unknown fields and never strip them when re-saving (rebuild from the full server record / system fields).
- Book sample warning: don't copy a design that stores model + archived CKRecords in UserDefaults, mixes Combine and actors, or posts ad hoc notifications. Use a real store and `@Observable` UI.

## Minimal CKSyncEngine skeleton

```swift
import CloudKit

actor SyncController: CKSyncEngineDelegate {
    static let zoneID = CKRecordZone.ID(zoneName: "Notes")
    private let store: NoteStore           // your persistence (SwiftData, SQLite, files)
    private var _engine: CKSyncEngine?
    // Built lazily: passing `self` as delegate inside an actor init conflicts with Swift 6 init isolation.
    private var engine: CKSyncEngine {
        if let _engine { return _engine }
        let config = CKSyncEngine.Configuration(
            database: CKContainer.default().privateCloudDatabase,
            stateSerialization: store.loadSyncState(),   // CKSyncEngine.State.Serialization?
            delegate: self)
        let made = CKSyncEngine(config)
        _engine = made
        return made
    }

    init(store: NoteStore) { self.store = store }
    func start() { _ = engine }            // call at app launch

    func noteSaved(_ id: UUID) {
        engine.state.add(pendingRecordZoneChanges: [.saveRecord(recordID(id))])
    }
    func noteDeleted(_ id: UUID) {
        engine.state.add(pendingRecordZoneChanges: [.deleteRecord(recordID(id))])
    }
    private func recordID(_ id: UUID) -> CKRecord.ID {
        CKRecord.ID(recordName: id.uuidString, zoneID: Self.zoneID)
    }

    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        switch event {
        case .stateUpdate(let update):
            store.saveSyncState(update.stateSerialization)
        case .accountChange(let change):
            switch change.changeType {
            case .signIn:
                syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: Self.zoneID))])
            case .signOut, .switchAccounts:
                store.deleteAllSyncedDataAndState()
                _engine = nil                            // next access rebuilds with nil state
            @unknown default: break
            }
        case .fetchedRecordZoneChanges(let changes):
            for mod in changes.modifications { store.upsert(from: mod.record) }   // also keep system fields
            for del in changes.deletions { store.delete(recordName: del.recordID.recordName) }
        case .sentRecordZoneChanges(let sent):
            for saved in sent.savedRecords { store.updateSystemFields(saved) }
            for failure in sent.failedRecordSaves { await handle(failure, syncEngine) } // conflicts, zoneNotFound
        default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext,
                                   syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { context.options.scope.contains($0) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: pending) { id in
            guard let record = self.store.record(for: id) else {   // built from saved system fields
                syncEngine.state.remove(pendingRecordZoneChanges: [.saveRecord(id)])
                return nil
            }
            return record
        }
    }

    private func handle(_ failure: CKSyncEngine.Event.SentRecordZoneChanges.FailedRecordSave,
                        _ engine: CKSyncEngine) async { /* merge serverRecord, re-queue, recreate zone */ }
}
```

Swift 6: the delegate is called off the main actor; keep the store access isolated (actor or `@ModelActor`) and push UI updates to `@MainActor` `@Observable` models. `CKSyncEngineDelegate` is declared `AnyObject, Sendable` with nonisolated `async` requirements, so make the delegate an actor or a `Sendable` final class.

## Testing/debugging

- Test with **two real devices on the same iCloud account**; the Simulator works for basic CloudKit when signed in, but push delivery is unreliable there.
- CloudKit Console: inspect records per environment, reset the Development environment, check schema and indexes, view telemetry and logs.
- Before release: deploy schema, then install a TestFlight build and verify a create/edit/delete round trip (exercises Production).
- Test sign-out / account switch, "Delete iCloud data for this app" in Settings, airplane mode with queued edits, and conflicting edits on two devices.
- Ship a "Sync now" / diagnostic screen showing account status and last sync time; it pays for itself in support.
