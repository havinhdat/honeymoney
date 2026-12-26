import Foundation
import Testing
@testable import HoneyMoney

struct HouseholdSyncTests {
    private nonisolated static let date = Day(year: 2026, month: 12, day: 25).date(in: .utcGregorian)

    private final class Device {
        let repository: LocalLedgerRepository
        let cloud: SimulatedCloud
        let sync: HouseholdSync
        let store: LedgerStore

        init(_ server: SimulatedServer) {
            repository = LocalLedgerRepository(directory: URL.temporaryDirectory.appending(path: UUID().uuidString), now: { HouseholdSyncTests.date })
            cloud = SimulatedCloud(server: server, repository: repository, pollInterval: nil)
            sync = HouseholdSync(repository: repository, cloud: cloud)
            store = LedgerStore(repository: repository, rates: FixedRateSource(), sync: sync, calendar: .utcGregorian, now: { HouseholdSyncTests.date })
        }

        func add(_ text: String, day: Day? = nil) async -> Expense? {
            var draft = ExpenseDraft(day: day ?? store.today, paidBy: store.ownerId)
            draft.amountText = text
            return await store.add(draft, categoryId: "lunch")
        }

        func waitUntil(_ condition: () -> Bool) async {
            for _ in 0..<10_000 where !condition() { await Task.yield() }
        }
    }

    private let owner: Device
    private let partner: Device

    init() {
        let server = SimulatedServer(directory: URL.temporaryDirectory.appending(path: UUID().uuidString))
        owner = Device(server)
        partner = Device(server)
    }

    private func connect() async {
        await owner.store.load()
        await partner.store.load()
        await owner.sync.invite(ownerId: owner.store.ownerId)
        await owner.cloud.syncNow()
        await partner.sync.join(.simulated)
        await partner.waitUntil { partner.store.ownerId == Person.second.id && partner.sync.isOn }
        await owner.waitUntil { owner.sync.isOn }
    }

    @Test func phoneThatJoinsBelongsToTheOtherPerson() async {
        await connect()
        #expect(owner.store.ownerId == Person.first.id)
        #expect(partner.store.ownerId == Person.second.id)
        #expect(partner.sync.summary.role == .partner)
    }

    @Test func receivedExpenseAppearsInTheApp() async throws {
        await connect()
        let added = try #require(await owner.add("85"))
        await owner.cloud.syncNow()
        await partner.cloud.syncNow()
        await partner.waitUntil { !partner.store.expenses.isEmpty }
        #expect(partner.store.expenses.map(\.id) == [added.id])
        #expect(partner.store.expenses.first?.enteredBy == Person.first.id)
    }

    @Test func openEditKeepsAChangeThatArrived() async throws {
        await connect()
        let opened = try #require(await owner.add("85"))
        await owner.cloud.syncNow()
        await partner.cloud.syncNow()
        await partner.waitUntil { !partner.store.expenses.isEmpty }
        let received = try #require(partner.store.expenses.first)
        var memo = ExpenseDraft(received, locale: .current)
        memo.memo = "Bún"
        await partner.store.update(received, with: memo, categoryId: "dinner")
        await partner.cloud.syncNow()
        await owner.cloud.syncNow()
        await owner.waitUntil { owner.store.expenses.first?.memo == "Bún" }
        var amount = ExpenseDraft(opened, locale: .current)
        amount.amountText = "95"
        await owner.store.update(opened, with: amount, categoryId: opened.categoryId)
        let result = try #require(owner.store.expenses.first)
        #expect(result.memo == "Bún")
        #expect(result.categoryId == "dinner")
        #expect(result.amountVND == 95_000)
    }

    @Test func joinDoesNotCreateFixedCostsAgain() async throws {
        await owner.store.load()
        await owner.store.put(FixedCost(id: "net", categoryId: "internet", prices: [.init(from: YearMonth(year: 2026, month: 10), amountVND: 200_000)],
                                        dayOfMonth: 5, start: TestData.day("2026-10-05")))
        let deleted = try #require(owner.store.expenses.first)
        await owner.store.delete(deleted)
        await connect()
        await partner.cloud.syncNow()
        await partner.waitUntil { partner.store.expenses.count == 2 }
        #expect(partner.store.expenses.count == 2)
        #expect(partner.store.deletedExpenses.map(\.id) == [deleted.id])
    }

    @Test func invitationWithoutNetworkChangesNothing() async {
        await owner.store.load()
        await owner.cloud.setOffline(true)
        await owner.sync.invite(ownerId: owner.store.ownerId)
        #expect(owner.sync.failure == .notReachable)
        #expect(!owner.sync.isOn)
        _ = await partner.store.load()
        _ = await partner.add("10")
        await partner.sync.join(.simulated)
        #expect(partner.sync.failure == .invitationClosed)
        #expect(partner.store.expenses.count == 1)
    }

    @Test func stoppedPhoneKeepsItsData() async {
        await connect()
        _ = await partner.add("10")
        await partner.sync.stop()
        await partner.waitUntil { !partner.sync.isOn }
        #expect(!partner.sync.isOn)
        #expect(partner.store.expenses.count == 1)
    }

    @Test func samePurchaseFromBothPeopleIsMarked() {
        var mine = TestData.expense(85_000, on: "2026-12-25")
        mine.enteredBy = Person.first.id
        var theirs = TestData.expense(85_000, on: "2026-12-25", category: "restaurant")
        theirs.enteredBy = Person.second.id
        var again = TestData.expense(60_000, on: "2026-12-25")
        again.enteredBy = Person.first.id
        let imported = TestData.expense(85_000, on: "2026-12-25")
        #expect(SamePurchase.ids(in: [mine, theirs, again, imported]) == [mine.id, theirs.id])
        #expect(SamePurchase.ids(in: [mine, imported, again, again]).isEmpty)
    }
}
