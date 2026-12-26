import Foundation

actor LocalLedgerRepository: LedgerRepository {
    nonisolated let updates: AsyncStream<Void>

    private let fileURL: URL
    private let previousURL: URL
    private let damagedURL: URL
    private let beforeSharingURL: URL
    private let syncURL: URL
    private let now: @Sendable () -> Date
    private let announce: AsyncStream<Void>.Continuation
    private var hasKeptFile = false
    private var ledger: Ledger?
    private var loadedSync: SyncState?
    private var hasLoadedSync = false
    private var stoppedProblem: SyncProblem?

    init(directory: URL, now: @escaping @Sendable () -> Date = { Date() }) {
        fileURL = directory.appending(path: "ledger.json")
        previousURL = directory.appending(path: "ledger-previous.json")
        damagedURL = directory.appending(path: "ledger-damaged.json")
        beforeSharingURL = directory.appending(path: "ledger-before-sharing.json")
        syncURL = directory.appending(path: "sync.json")
        self.now = now
        (updates, announce) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
    }

    func load() async throws -> Ledger {
        try currentLedger()
    }

    func loadPrevious() async throws -> Ledger {
        do {
            return try LedgerCoding.decode(try Data(contentsOf: previousURL))
        } catch {
            throw LedgerError.noPreviousCopy
        }
    }

    func save(_ changes: [LedgerChange]) async throws {
        guard var state = try currentSync() else {
            let start = try startingLedger(for: changes)
            var changed = start
            changed.apply(changes)
            try write(changed)
            return
        }
        guard let before = try? currentLedger() else {
            try replaceUnreadableLedger(changes, state: state)
            return
        }
        let reconciled = changes.map { reconcile($0, with: before) }
        var after = before
        after.apply(reconciled)
        let names = Set(reconciled.flatMap(\.recordNames))
        let old = before.syncItems(named: names)
        for (name, item) in after.syncItems(named: names) where old[name] != item {
            state.pending[name] = PendingChange(base: state.pending[name].map(\.base) ?? old[name], editedAt: now())
        }
        try write(state)
        try write(after)
        announce.yield()
    }
}

extension LocalLedgerRepository {
    var pendingNames: [String] {
        get throws {
            guard let state = try currentSync() else { return [] }
            return state.pending.keys.sorted { SyncKind.sendsBefore($0, $1) }
        }
    }

    var engineState: Data? {
        get throws { try currentSync()?.engine }
    }

    var zoneOwner: String? {
        get throws { try currentSync()?.zoneOwner }
    }

    var summary: SyncSummary {
        get throws {
            guard let state = try currentSync() else { return SyncSummary(problem: stoppedProblem) }
            return SyncSummary(
                role: state.role,
                pendingCount: state.pending.count,
                hasAllData: state.hasAllData,
                needsPerson: state.needsPerson,
                householdOwnerId: try currentLedger().householdOwnerId,
                lastSync: state.lastSync,
                problem: state.problem
            )
        }
    }

    func startAsOwner(personId: String) throws {
        var changed = try currentLedger()
        changed.householdOwnerId = personId
        let editedAt = now()
        let pending = changed.syncItems.map { ($0.recordName, PendingChange(base: nil, editedAt: editedAt)) }
        try write(SyncState(
            role: .owner,
            pending: Dictionary(pending, uniquingKeysWith: { first, _ in first }),
            hasAllData: true,
            needsPerson: false
        ))
        try write(changed)
        stoppedProblem = nil
        announce.yield()
    }

    func startAsPartner(zoneOwner: String?) throws {
        let before = try currentLedger()
        try store({ try LedgerCoding.encode(before) }, in: beforeSharingURL)
        try write(.initial)
        try write(SyncState(role: .partner, zoneOwner: zoneOwner, hasAllData: false, needsPerson: true))
        stoppedProblem = nil
        announce.yield()
    }

    func connect(to household: FoundHousehold, as personId: String?, insteadOf previousPersonId: String) throws {
        var changed = try currentLedger()
        try store({ try LedgerCoding.encode(changed) }, in: beforeSharingURL)
        if let personId, personId != previousPersonId, changed.people.allSatisfy({ $0.realName == nil }) {
            changed.exchangePeople(personId, previousPersonId)
        }
        changed.householdOwnerId = nil
        let pending = changed.syncItems.map { item in
            (item.recordName, PendingChange(base: nil, editedAt: item.expense?.updatedAt ?? Date(timeIntervalSince1970: 0)))
        }
        try write(SyncState(
            role: household.role,
            zoneOwner: household.zoneOwner,
            pending: Dictionary(pending, uniquingKeysWith: { first, _ in first }),
            hasAllData: false,
            needsPerson: false
        ))
        try write(changed)
        stoppedProblem = nil
        announce.yield()
    }

    func resetToShared(_ household: FoundHousehold) throws {
        if let before = try? currentLedger() {
            try store({ try LedgerCoding.encode(before) }, in: beforeSharingURL)
        }
        try write(SyncState(role: household.role, zoneOwner: household.zoneOwner, hasAllData: false, needsPerson: false))
        try write(.initial)
        stoppedProblem = nil
        announce.yield()
    }

    func stopSync(problem: SyncProblem? = nil) throws {
        do {
            if FileManager.default.fileExists(atPath: syncURL.path) {
                try FileManager.default.removeItem(at: syncURL)
            }
        } catch {
            throw LedgerError.notSaved
        }
        loadedSync = nil
        hasLoadedSync = true
        stoppedProblem = problem
        announce.yield()
    }

    func records(named names: [String]) throws -> [SyncRecord] {
        guard let state = try currentSync() else { return [] }
        return try currentLedger().syncItems(named: names).compactMap { name, item in
            state.pending[name].map { SyncRecord(item, updatedAt: $0.editedAt) }
        }
    }

    func finishSending(_ sent: [SyncRecord]) throws {
        guard var state = try currentSync(), !sent.isEmpty else { return }
        if state.problem == .storageFull { state.problem = nil }
        state.lastSync = now()
        let current = try currentLedger().syncItems(named: sent.map(\.item.recordName))
        for record in sent {
            let name = record.item.recordName
            guard state.pending[name] != nil else { continue }
            if let item = current[name], try SyncCoding.encode(SyncRecord(item, updatedAt: record.updatedAt)) != SyncCoding.encode(record) {
                state.pending[name]?.base = record.item
            } else {
                state.pending[name] = nil
            }
        }
        try write(state)
        announce.yield()
    }

    func receive(_ records: [SyncRecord]) throws {
        guard var state = try currentSync(), !records.isEmpty else { return }
        var changed = try currentLedger()
        let current = changed.syncItems(named: records.map(\.item.recordName))
        var received: [SyncItem] = []
        for record in records {
            let name = record.item.recordName
            guard let pending = state.pending[name], let item = current[name] else {
                received.append(record.item)
                continue
            }
            let merged = SyncMerge.merge(base: pending.base, local: SyncRecord(item, updatedAt: pending.editedAt), remote: record)
            if try SyncCoding.isSameContent(merged.item, record.item) {
                received.append(record.item)
                state.pending[name] = nil
            } else {
                received.append(merged.item)
                state.pending[name]?.base = record.item
            }
        }
        changed.put(received)
        try write(changed)
        try write(state)
        announce.yield()
    }

    func saveEngine(_ data: Data?) throws {
        try updateSync { $0.engine = data }
    }

    func finishFetching() throws {
        let time = now()
        try updateSync {
            $0.hasAllData = true
            $0.lastSync = time
            if $0.problem != .storageFull { $0.problem = nil }
        }
        announce.yield()
    }

    func finishChoosingPerson() throws {
        try updateSync { $0.needsPerson = false }
        announce.yield()
    }

    func report(_ problem: SyncProblem?) throws {
        try updateSync { $0.problem = problem }
        announce.yield()
    }

    func sendEverythingAgain() throws {
        let editedAt = now()
        let names = try currentLedger().syncItems.map(\.recordName)
        try updateSync { state in
            for name in names where state.pending[name] == nil {
                state.pending[name] = PendingChange(base: nil, editedAt: editedAt)
            }
            state.engine = nil
        }
    }
}

private extension LocalLedgerRepository {
    func currentLedger() throws -> Ledger {
        if let ledger { return ledger }
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            ledger = .initial
            return .initial
        }
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            throw LedgerError.unavailable
        }
        let loaded = try LedgerCoding.decode(data)
        ledger = loaded
        return loaded
    }

    func startingLedger(for changes: [LedgerChange]) throws -> Ledger {
        if case .replaceAll(let replacement) = changes.first { return replacement }
        return try currentLedger()
    }

    func currentSync() throws -> SyncState? {
        if hasLoadedSync { return loadedSync }
        guard FileManager.default.fileExists(atPath: syncURL.path) else {
            hasLoadedSync = true
            return nil
        }
        let data: Data
        do {
            data = try Data(contentsOf: syncURL)
        } catch {
            throw LedgerError.unavailable
        }
        do {
            loadedSync = try JSONDecoder().decode(SyncState.self, from: data)
        } catch {
            stoppedProblem = .stopped
        }
        hasLoadedSync = true
        return loadedSync
    }

    func updateSync(_ change: (inout SyncState) -> Void) throws {
        guard var state = try currentSync() else { return }
        let old = state
        change(&state)
        guard state != old else { return }
        try write(state)
    }

    func reconcile(_ change: LedgerChange, with ledger: Ledger) -> LedgerChange {
        switch change {
        case .updateExpense(let from, let to):
            guard let current = ledger.expenses.first(where: { $0.id == to.id }), current != from else { return change }
            return .updateExpense(from: current, to: ThreeWayMerge(base: from, local: to, remote: current, isLocalLater: true).merged)
        case .replaceAll(let backup):
            return .replaceAll(ledger.restoring(backup, now: now()))
        default:
            return change
        }
    }

    func replaceUnreadableLedger(_ changes: [LedgerChange], state: SyncState) throws {
        guard case .replaceAll(var changed) = changes.first else {
            _ = try currentLedger()
            return
        }
        changed.apply(changes)
        var state = state
        let editedAt = now()
        for name in changed.syncItems.map(\.recordName) {
            state.pending[name] = PendingChange(base: nil, editedAt: editedAt)
        }
        state.engine = nil
        try write(state)
        try write(changed)
        announce.yield()
    }

    func write(_ changed: Ledger) throws {
        try keepCurrentFile()
        try store({ try LedgerCoding.encode(changed) }, in: fileURL)
        ledger = changed
    }

    func write(_ state: SyncState) throws {
        try store({ try JSONEncoder().encode(state) }, in: syncURL)
        loadedSync = state
        hasLoadedSync = true
    }

    func keepCurrentFile() throws {
        guard !hasKeptFile, FileManager.default.fileExists(atPath: fileURL.path) else { return }
        let target = ledger == nil ? damagedURL : previousURL
        try store({ try Data(contentsOf: fileURL) }, in: target)
        hasKeptFile = true
    }

    func store(_ data: () throws -> Data, in url: URL) throws {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data().write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            throw LedgerError.notSaved
        }
    }
}
