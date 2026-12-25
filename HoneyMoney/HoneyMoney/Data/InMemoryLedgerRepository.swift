import Foundation

actor InMemoryLedgerRepository: LedgerRepository {
    private(set) var ledger: Ledger
    private var failsToSave = false

    init(ledger: Ledger = .initial) {
        self.ledger = ledger
    }

    func load() async throws -> Ledger {
        ledger
    }

    func save(_ changes: [LedgerChange]) async throws {
        guard !failsToSave else { throw LedgerError.notSaved }
        ledger.apply(changes)
    }

    func loadPrevious() async throws -> Ledger {
        throw LedgerError.noPreviousCopy
    }

    func setFailsToSave(_ value: Bool) {
        failsToSave = value
    }
}
