import Foundation

nonisolated enum SyncRole: String, Codable, Sendable {
    case owner, partner
}

nonisolated enum SyncProblem: String, Codable, Sendable {
    case noAccount, accountChanged, storageFull, sharingEnded, needsUpdate, stopped
}

nonisolated struct PendingChange: Codable, Hashable, Sendable {
    var base: SyncItem?
    var editedAt: Date
}

nonisolated struct SyncState: Codable, Hashable, Sendable {
    let role: SyncRole
    var zoneOwner: String?
    var pending: [String: PendingChange] = [:]
    var engine: Data?
    var hasAllData: Bool
    var needsPerson: Bool
    var lastSync: Date?
    var problem: SyncProblem?
}

nonisolated struct SyncSummary: Hashable, Sendable {
    var role: SyncRole?
    var pendingCount = 0
    var hasAllData = true
    var needsPerson = false
    var householdOwnerId: String?
    var lastSync: Date?
    var problem: SyncProblem?
}
