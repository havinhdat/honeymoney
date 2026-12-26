import CloudKit
import Foundation

actor CloudKitCloud: HouseholdCloud {
    private static let recordsPerRequest = 250

    private let repository: LocalLedgerRepository
    private let container: CKContainer
    private var engine: CKSyncEngine?
    private var zoneId = CloudSettings.zoneId(owner: nil)
    private var role: SyncRole?
    private var serverRecords: [String: CKRecord] = [:]
    private var mustReadAgain = false

    init(repository: LocalLedgerRepository, container: CKContainer = CKContainer(identifier: CloudSettings.containerId)) {
        self.repository = repository
        self.container = container
    }

    func start() async {
        guard engine == nil else { return }
        do {
            guard let role = try await repository.summary.role else { return }
            let saved = try await repository.engineState
            let zoneOwner = try await repository.zoneOwner
            guard engine == nil else { return }
            zoneId = CloudSettings.zoneId(owner: zoneOwner)
            self.role = role
            mustReadAgain = false
            let created = CKSyncEngine(CKSyncEngine.Configuration(
                database: database(for: role),
                stateSerialization: try saved.map { try JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: $0) },
                delegate: self
            ))
            engine = created
            if role == .owner && saved == nil {
                created.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneId))])
            }
            await sendSoon()
        } catch {
            engine = nil
        }
    }

    func sendSoon() async {
        await send { _ in true }
    }

    func syncNow() async {
        if mustReadAgain { engine = nil }
        await start()
        guard let engine else { return }
        await sendSoon()
        do {
            try await engine.fetchChanges()
            try await engine.sendChanges()
            if try await repository.summary.hasAllData && !mustReadAgain { try await repository.finishFetching() }
        } catch let error as CKError {
            await report(error)
        } catch {
            mustReadAgain = true
        }
    }

    func findHousehold() async throws -> FoundHousehold? {
        guard try await container.accountStatus() == .available else { throw HouseholdCloudError.noAccount }
        if let shared = try await findHousehold(role: .partner) { return shared }
        return try await findHousehold(role: .owner)
    }

    private func findHousehold(role: SyncRole) async throws -> FoundHousehold? {
        let database = database(for: role)
        for zone in try await database.allRecordZones() where zone.zoneID.zoneName == CloudSettings.zoneName {
            let name = SyncKind.settings.recordName(id: HouseholdSettings.id)
            guard let record = try await record(CKRecord.ID(recordName: name, zoneID: zone.zoneID), in: database) else { continue }
            let settings = try SyncCoding.decode(CloudRecordCoding.fields(of: record)).item.settings
            let zoneOwner = role == .partner ? zone.zoneID.ownerName : nil
            return FoundHousehold(role: role, zoneOwner: zoneOwner, ownerPersonId: settings?.ownerId)
        }
        return nil
    }

    func invite() async throws -> HouseholdInvitation {
        guard try await container.accountStatus() == .available else { throw HouseholdCloudError.noAccount }
        let database = container.privateCloudDatabase
        let zone = CKRecordZone(zoneID: CloudSettings.zoneId(owner: nil))
        _ = try await database.save(zone)
        let shareId = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone.zoneID)
        if let share = try await record(shareId, in: database) as? CKShare { return .cloudKit(share, container) }
        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = "Honey Money"
        share.publicPermission = .none
        guard let saved = try await database.save(share) as? CKShare else { throw HouseholdCloudError.notReachable }
        return .cloudKit(saved, container)
    }

    func accept(_ request: JoinRequest) async throws -> String? {
        guard case .cloudKit(let metadata) = request else { throw HouseholdCloudError.noInvitation }
        guard metadata.participantRole != .owner else { throw HouseholdCloudError.ownInvitation }
        return try await container.accept(metadata).recordID.zoneID.ownerName
    }

    func endShare() async throws {
        guard try await container.accountStatus() == .available else { throw HouseholdCloudError.noAccount }
        let shareId = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: CloudSettings.zoneId(owner: nil))
        do {
            _ = try await container.privateCloudDatabase.deleteRecord(withID: shareId)
        } catch let error as CKError {
            guard [.unknownItem, .zoneNotFound, .userDeletedZone].contains(error.code) else { throw error }
        }
    }

    private func record(_ id: CKRecord.ID, in database: CKDatabase) async throws -> CKRecord? {
        do {
            return try await database.record(for: id)
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
    }

    func stop(leaving: Bool) async {
        let leftZone = zoneId
        let wasPartner = role == .partner
        await engine?.cancelOperations()
        forgetEngine()
        guard leaving, wasPartner else { return }
        let shareId = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: leftZone)
        _ = try? await container.sharedCloudDatabase.deleteRecord(withID: shareId)
    }

    private func send(where isIncluded: (String) -> Bool) async {
        guard let engine, let names = try? await repository.pendingNames else { return }
        engine.state.add(pendingRecordZoneChanges: names.filter(isIncluded).map {
            .saveRecord(CKRecord.ID(recordName: $0, zoneID: zoneId))
        })
    }

    private func database(for role: SyncRole) -> CKDatabase {
        role == .owner ? container.privateCloudDatabase : container.sharedCloudDatabase
    }

    private func forgetEngine() {
        engine = nil
        role = nil
        serverRecords = [:]
    }
}

extension CloudKitCloud: CKSyncEngineDelegate {
    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        guard syncEngine === engine else { return }
        do {
            switch event {
            case .stateUpdate(let update):
                guard !mustReadAgain else { return }
                try await repository.saveEngine(try JSONEncoder().encode(update.stateSerialization))
            case .accountChange(let change):
                try await handle(change)
            case .fetchedDatabaseChanges(let changes):
                try await handle(changes, syncEngine)
            case .fetchedRecordZoneChanges(let changes):
                try await receive(changes.modifications.map(\.record))
            case .didFetchRecordZoneChanges(let fetched):
                guard fetched.zoneID == zoneId, fetched.error == nil, !mustReadAgain else { return }
                try await repository.finishFetching()
            case .sentRecordZoneChanges(let sent):
                try await handle(sent, syncEngine)
            default:
                return
            }
        } catch {
            mustReadAgain = true
        }
    }

    func nextRecordZoneChangeBatch(
        _ context: CKSyncEngine.SendChangesContext,
        syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let changes = syncEngine.state.pendingRecordZoneChanges
            .filter { context.options.scope.contains($0) }
            .prefix(Self.recordsPerRequest)
        let ids = changes.compactMap { change in
            if case .saveRecord(let id) = change { id } else { nil }
        }
        guard !ids.isEmpty, let records = try? await repository.records(named: ids.map(\.recordName)) else { return nil }
        let prepared = Dictionary(
            records.compactMap { record in cloudRecord(for: record).map { ($0.recordID, $0) } },
            uniquingKeysWith: { first, _ in first }
        )
        syncEngine.state.remove(pendingRecordZoneChanges: ids.filter { prepared[$0] == nil }.map { .saveRecord($0) })
        guard !prepared.isEmpty else { return await nextBatchAfterSkipping(context, syncEngine) }
        return await CKSyncEngine.RecordZoneChangeBatch(pendingChanges: Array(changes)) { prepared[$0] }
    }

    private func nextBatchAfterSkipping(
        _ context: CKSyncEngine.SendChangesContext,
        _ syncEngine: CKSyncEngine
    ) async -> CKSyncEngine.RecordZoneChangeBatch? {
        guard syncEngine.state.pendingRecordZoneChanges.contains(where: { context.options.scope.contains($0) }) else { return nil }
        return await nextRecordZoneChangeBatch(context, syncEngine: syncEngine)
    }

    private func cloudRecord(for record: SyncRecord) -> CKRecord? {
        guard let fields = try? SyncCoding.encode(record) else { return nil }
        let cloudRecord = serverRecords[fields.recordName]
            ?? CKRecord(recordType: fields.kind.rawValue, recordID: CKRecord.ID(recordName: fields.recordName, zoneID: zoneId))
        CloudRecordCoding.write(fields, to: cloudRecord)
        return cloudRecord
    }

    private func receive(_ records: [CKRecord]) async throws {
        var decoded: [SyncRecord] = []
        for record in records where record.recordID.zoneID == zoneId && !(record is CKShare) {
            do {
                decoded.append(try SyncCoding.decode(CloudRecordCoding.fields(of: record)))
            } catch {
                mustReadAgain = true
                try await repository.report(.needsUpdate)
            }
        }
        try await repository.receive(decoded)
    }

    private func handle(_ change: CKSyncEngine.Event.AccountChange) async throws {
        switch change.changeType {
        case .signIn:
            try await repository.report(nil)
            if role == .owner {
                engine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneId))])
            }
            await sendSoon()
        case .signOut:
            try await repository.report(.noAccount)
        case .switchAccounts:
            forgetEngine()
            try await repository.stopSync(problem: .accountChanged)
        @unknown default:
            return
        }
    }

    private func handle(_ changes: CKSyncEngine.Event.FetchedDatabaseChanges, _ syncEngine: CKSyncEngine) async throws {
        guard let deletion = changes.deletions.first(where: { $0.zoneID == zoneId }) else { return }
        if role == .owner && deletion.reason == .encryptedDataReset {
            try await sendEverythingAgain(syncEngine)
        } else {
            let problem: SyncProblem = role == .partner ? .sharingEnded : .stopped
            forgetEngine()
            try await repository.stopSync(problem: problem)
        }
    }

    private func handle(_ sent: CKSyncEngine.Event.SentRecordZoneChanges, _ syncEngine: CKSyncEngine) async throws {
        for record in sent.savedRecords { serverRecords[record.recordID.recordName] = nil }
        try await repository.finishSending(sent.savedRecords.map { try SyncCoding.decode(CloudRecordCoding.fields(of: $0)) })
        var newer: [CKRecord] = []
        var retried = Set(sent.savedRecords.map(\.recordID.recordName))
        for failure in sent.failedRecordSaves {
            let name = failure.record.recordID.recordName
            switch failure.error.code {
            case .serverRecordChanged:
                guard let record = failure.error.serverRecord else { continue }
                serverRecords[name] = record
                newer.append(record)
                retried.insert(name)
            case .unknownItem:
                serverRecords[name] = nil
                retried.insert(name)
            case .zoneNotFound, .userDeletedZone:
                try await handleMissingZone(failure.error, syncEngine)
                return
            default:
                await report(failure.error)
            }
        }
        try await receive(newer)
        await send { retried.contains($0) }
    }

    private func handleMissingZone(_ error: CKError, _ syncEngine: CKSyncEngine) async throws {
        if role == .owner && error.userInfo[CKErrorUserDidResetEncryptedDataKey] != nil {
            syncEngine.state.add(pendingDatabaseChanges: [.deleteZone(zoneId)])
            try await sendEverythingAgain(syncEngine)
        } else if role == .owner && error.code == .zoneNotFound {
            try await sendEverythingAgain(syncEngine)
        } else {
            let problem: SyncProblem = role == .partner ? .sharingEnded : .stopped
            forgetEngine()
            try await repository.stopSync(problem: problem)
        }
    }

    private func sendEverythingAgain(_ syncEngine: CKSyncEngine) async throws {
        serverRecords = [:]
        try await repository.sendEverythingAgain()
        syncEngine.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: zoneId))])
        await sendSoon()
    }

    private func report(_ error: CKError) async {
        let problem: SyncProblem? = switch error.code {
        case .quotaExceeded: .storageFull
        case .notAuthenticated: .noAccount
        case .incompatibleVersion: .needsUpdate
        default: nil
        }
        guard let problem else { return }
        do {
            try await repository.report(problem)
        } catch {
            mustReadAgain = true
        }
    }
}
