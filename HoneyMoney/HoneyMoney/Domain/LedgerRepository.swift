import Foundation

nonisolated protocol LedgerRepository: Sendable {
    func load() async throws -> Ledger
    func save(_ changes: [LedgerChange]) async throws
    func loadPrevious() async throws -> Ledger
}

nonisolated enum LedgerError: Error, Equatable {
    case unreadable
    case unavailable
    case noPreviousCopy
    case newerVersion
    case notSaved
}
