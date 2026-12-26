import Foundation
import Synchronization
import Testing
@testable import HoneyMoney

nonisolated final class SyncClock: Sendable {
    private let seconds = Mutex(1_800_000_000.0)

    var now: Date {
        seconds.withLock { value in
            value += 1
            return Date(timeIntervalSince1970: value)
        }
    }
}

struct SyncPhone {
    let repository: LocalLedgerRepository
    let cloud: SimulatedCloud

    func sync() async {
        await cloud.syncNow()
    }

    var ledger: Ledger {
        get async throws { try await repository.load() }
    }

    func expense(_ id: String) async throws -> Expense {
        try #require(try await ledger.expenses.first { $0.id == id })
    }

    func edit(_ id: String, at date: Date, by person: String, _ change: (inout Expense) -> Void) async throws {
        let old = try await expense(id)
        var new = old
        change(&new)
        new.updatedAt = date
        new.updatedBy = person
        try await repository.save([.updateExpense(from: old, to: new)])
    }
}

struct SyncTestHousehold {
    let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
    let clock = SyncClock()
    let owner: SyncPhone
    let partner: SyncPhone

    init() {
        let server = SimulatedServer(directory: directory.appending(path: "server"))
        let clock = clock
        func phone(_ name: String) -> SyncPhone {
            let repository = LocalLedgerRepository(directory: URL.temporaryDirectory.appending(path: UUID().uuidString), now: { clock.now })
            return SyncPhone(repository: repository, cloud: SimulatedCloud(server: server, repository: repository, pollInterval: nil))
        }
        owner = phone("owner")
        partner = phone("partner")
    }

    func connect(_ expenses: [Expense] = []) async throws {
        try await owner.repository.save(expenses.map(LedgerChange.addExpense))
        try await owner.repository.startAsOwner(personId: Person.first.id)
        _ = try await owner.cloud.invite()
        await owner.sync()
        _ = try await partner.cloud.accept(.simulated)
        try await partner.repository.startAsPartner(zoneOwner: nil)
        await partner.sync()
    }

    func settle() async throws {
        for _ in 0..<3 {
            await owner.sync()
            await partner.sync()
        }
        let first = try await owner.ledger
        let second = try await partner.ledger
        #expect(try contents(first) == contents(second))
        #expect(try await owner.repository.pendingNames.isEmpty)
        #expect(try await partner.repository.pendingNames.isEmpty)
    }

    private func contents(_ ledger: Ledger) throws -> Set<SyncFields> {
        Set(try ledger.syncItems.map { try SyncCoding.encode(SyncRecord($0, updatedAt: .distantPast)) })
    }
}
