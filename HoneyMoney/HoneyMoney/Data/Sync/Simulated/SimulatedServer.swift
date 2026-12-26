#if DEBUG
import Foundation

nonisolated struct SimulatedServer: Sendable {
    nonisolated struct StoredRecord: Codable, Sendable {
        let fields: SyncFields
        let version: Int
    }

    nonisolated struct SaveRequest: Sendable {
        let fields: SyncFields
        let knownVersion: Int?
    }

    nonisolated struct SaveResult: Sendable {
        var savedNames: [String] = []
        var newerRecords: [StoredRecord] = []
    }

    nonisolated struct Page: Sendable {
        let records: [SyncFields]
        let token: Int
        let hasMore: Bool
    }

    private nonisolated struct Contents: Codable {
        var token = 0
        var hasZone = false
        var isInvitationOpen = false
        var hasPartner = false
        var records: [String: StoredRecord] = [:]
    }

    static let largestRequest = 250

    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    var token: Int {
        get throws { try read(\.token) }
    }

    var hasZone: Bool {
        get throws { try read(\.hasZone) }
    }

    var isInvitationOpen: Bool {
        get throws { try read(\.isInvitationOpen) }
    }

    var hasPartner: Bool {
        get throws { try read(\.hasPartner) }
    }

    func fields(named name: String) throws -> SyncFields? {
        try locked { try load().records[name]?.fields }
    }

    func createZone() throws {
        try change { $0.hasZone = true }
    }

    func deleteZone() throws {
        try change {
            let token = $0.token + 1
            $0 = Contents()
            $0.token = token
        }
    }

    func openInvitation() throws {
        try change { $0.isInvitationOpen = true }
    }

    func acceptInvitation() throws {
        let accepted = try change { contents in
            guard contents.isInvitationOpen else { return false }
            contents.isInvitationOpen = false
            contents.hasPartner = true
            return true
        }
        guard accepted else { throw HouseholdCloudError.noInvitation }
    }

    func endShare() throws {
        try change {
            $0.isInvitationOpen = false
            $0.hasPartner = false
        }
    }

    func removePartner() throws {
        try change { $0.hasPartner = false }
    }

    func save(_ requests: [SaveRequest]) throws -> SaveResult {
        guard requests.count <= Self.largestRequest else { throw HouseholdCloudError.notReachable }
        return try change { contents in
            var result = SaveResult()
            for request in requests {
                let name = request.fields.recordName
                if let stored = contents.records[name], stored.version != request.knownVersion {
                    result.newerRecords.append(stored)
                    continue
                }
                contents.token += 1
                contents.records[name] = StoredRecord(fields: request.fields, version: contents.token)
                result.savedNames.append(name)
            }
            return result
        }
    }

    func changes(after token: Int, limit: Int = 200) throws -> Page {
        try locked {
            let contents = try load()
            let changed = contents.records.values.filter { $0.version > token }.sorted { $0.version < $1.version }
            let page = changed.prefix(limit)
            return Page(records: page.map(\.fields), token: page.last?.version ?? max(token, contents.token), hasMore: changed.count > limit)
        }
    }

    private func read<Value>(_ path: KeyPath<Contents, Value>) throws -> Value {
        try locked { try load()[keyPath: path] }
    }

    @discardableResult
    private func change<Value>(_ body: (inout Contents) throws -> Value) throws -> Value {
        try locked {
            var contents = try load()
            let value = try body(&contents)
            try JSONEncoder().encode(contents).write(to: directory.appending(path: "server.json"), options: .atomic)
            return value
        }
    }

    private func load() throws -> Contents {
        let url = directory.appending(path: "server.json")
        guard FileManager.default.fileExists(atPath: url.path) else { return Contents() }
        return try JSONDecoder().decode(Contents.self, from: Data(contentsOf: url))
    }

    private func locked<Value>(_ body: () throws -> Value) throws -> Value {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let lock = open(directory.appending(path: "lock").path, O_CREAT | O_RDWR, 0o644)
        guard lock >= 0, flock(lock, LOCK_EX) == 0 else { throw HouseholdCloudError.notReachable }
        defer {
            flock(lock, LOCK_UN)
            close(lock)
        }
        return try body()
    }
}
#endif
