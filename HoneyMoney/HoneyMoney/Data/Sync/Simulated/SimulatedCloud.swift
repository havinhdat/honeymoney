#if DEBUG
import Foundation

actor SimulatedCloud: HouseholdCloud {
    nonisolated let server: SimulatedServer

    private let repository: LocalLedgerRepository
    private let pollInterval: Duration?
    private let account: SyncRole?
    private(set) var isOffline = false
    private var knownVersions: [String: Int] = [:]
    private var polling: Task<Void, Never>?
    private var isSyncing = false
    private var needsAnotherSync = false

    init(server: SimulatedServer, repository: LocalLedgerRepository, pollInterval: Duration? = .seconds(1), account: SyncRole? = nil) {
        self.server = server
        self.repository = repository
        self.pollInterval = pollInterval
        self.account = account
    }

    func setOffline(_ value: Bool) async {
        isOffline = value
        if !value { await syncNow() }
    }

    func start() async {
        guard polling == nil, let pollInterval else { return }
        polling = Task { [weak self] in
            while !Task.isCancelled {
                await self?.syncNow()
                try? await Task.sleep(for: pollInterval)
            }
        }
    }

    func sendSoon() async {
        guard pollInterval != nil else { return }
        await syncNow()
    }

    func syncNow() async {
        guard !isSyncing else {
            needsAnotherSync = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        repeat {
            needsAnotherSync = false
            do {
                try await syncOnce()
            } catch {
                needsAnotherSync = false
            }
        } while needsAnotherSync
    }

    func findHousehold() async throws -> FoundHousehold? {
        guard !isOffline else { throw HouseholdCloudError.notReachable }
        guard let account, try server.hasZone, try account == .owner || server.hasPartner,
              let fields = try server.fields(named: SyncKind.settings.recordName(id: HouseholdSettings.id))
        else { return nil }
        return FoundHousehold(role: account, zoneOwner: nil, ownerPersonId: try SyncCoding.decode(fields).item.settings?.ownerId)
    }

    func invite() async throws -> HouseholdInvitation {
        guard !isOffline else { throw HouseholdCloudError.notReachable }
        try server.createZone()
        try server.openInvitation()
        return .simulated
    }

    func accept(_ request: JoinRequest) async throws -> String? {
        guard !isOffline else { throw HouseholdCloudError.notReachable }
        try server.acceptInvitation()
        return nil
    }

    func endShare() async throws {
        guard !isOffline else { throw HouseholdCloudError.notReachable }
        try server.endShare()
    }

    func stop(leaving: Bool) async {
        polling?.cancel()
        polling = nil
        knownVersions = [:]
        guard leaving, !isOffline else { return }
        try? server.removePartner()
    }

    private func syncOnce() async throws {
        guard !isOffline, let role = try await repository.summary.role else { return }
        if role == .owner { try server.createZone() }
        if try role == .partner && !(server.hasZone && server.hasPartner) {
            await stop(leaving: false)
            try await repository.stopSync(problem: .sharingEnded)
            return
        }
        try await fetch()
        try await send()
    }

    private func fetch() async throws {
        var token = try await repository.engineState.flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0
        let isFirst = try await repository.engineState == nil
        guard try isFirst || server.token != token else { return }
        var hasMore = true
        while hasMore {
            let page = try server.changes(after: token)
            try await repository.receive(page.records.map(SyncCoding.decode))
            token = page.token
            hasMore = page.hasMore
            try await repository.saveEngine(Data("\(token)".utf8))
        }
        try await repository.finishFetching()
    }

    private func send() async throws {
        for _ in 0..<200 {
            let names = try await repository.pendingNames.prefix(SimulatedServer.largestRequest)
            guard !names.isEmpty else { return }
            let records = try await repository.records(named: Array(names))
            let requests = try records.map { record in
                SimulatedServer.SaveRequest(fields: try SyncCoding.encode(record), knownVersion: knownVersions[record.item.recordName])
            }
            guard !isOffline else { return }
            let result = try server.save(requests)
            for name in result.savedNames { knownVersions[name] = nil }
            for record in result.newerRecords { knownVersions[record.fields.recordName] = record.version }
            let saved = Set(result.savedNames)
            try await repository.finishSending(records.filter { saved.contains($0.item.recordName) })
            try await repository.receive(result.newerRecords.map { try SyncCoding.decode($0.fields) })
        }
    }
}
#endif
