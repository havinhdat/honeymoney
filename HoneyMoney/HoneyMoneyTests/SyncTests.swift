import Foundation
import Testing
@testable import HoneyMoney

struct SyncTests {
    private let household = SyncTestHousehold()
    private let early = TestData.now.addingTimeInterval(100)
    private let late = TestData.now.addingTimeInterval(200)

    private func lunch(_ id: String = "lunch-1", _ amount: Int = 85_000) -> Expense {
        Expense(id: id, amountVND: amount, day: TestData.day("2026-12-25"), categoryId: "lunch", memo: "Phở",
                paidBy: Person.first.id, enteredBy: Person.first.id, createdAt: TestData.now)
    }

    @Test func partnerReceivesTheDataOfTheOwner() async throws {
        try await household.connect([lunch()])
        #expect(try await household.partner.expense("lunch-1") == lunch())
        #expect(try await household.partner.repository.summary.hasAllData)
        #expect(try await household.partner.ledger.householdOwnerId == Person.first.id)
        try await household.settle()
    }

    @Test func expensesFromBothPhonesArriveOnBoth() async throws {
        try await household.connect()
        try await household.owner.repository.save([.addExpense(lunch("a"))])
        try await household.partner.repository.save([.addExpense(lunch("b"))])
        try await household.settle()
        #expect(Set(try await household.owner.ledger.expenses.map(\.id)) == ["a", "b"])
    }

    @Test func offlineChangesArriveWhenTheNetworkReturns() async throws {
        try await household.connect([lunch()])
        await household.partner.cloud.setOffline(true)
        try await household.partner.repository.save([.addExpense(lunch("offline"))])
        try await household.partner.edit("lunch-1", at: early, by: Person.second.id) { $0.deletedAt = early }
        await household.partner.sync()
        #expect(try await household.partner.repository.summary.pendingCount == 2)
        await household.owner.sync()
        #expect(try await household.owner.ledger.expenses.count == 1)
        await household.partner.cloud.setOffline(false)
        try await household.settle()
        #expect(try await household.owner.expense("lunch-1").deletedAt == early)
        #expect(try await household.owner.ledger.expenses.count == 2)
    }

    @Test func editsOfDifferentFieldsBothStay() async throws {
        try await household.connect([lunch()])
        try await household.owner.edit("lunch-1", at: late, by: Person.first.id) { $0.amountVND = 90_000 }
        try await household.partner.edit("lunch-1", at: early, by: Person.second.id) { $0.memo = "Bún" }
        try await household.settle()
        let result = try await household.owner.expense("lunch-1")
        #expect(result.amountVND == 90_000)
        #expect(result.memo == "Bún")
    }

    @Test(arguments: [true, false])
    func laterEditOfTheSameFieldStays(ownerSyncsFirst: Bool) async throws {
        try await household.connect([lunch()])
        try await household.owner.edit("lunch-1", at: late, by: Person.first.id) { $0.amountVND = 90_000 }
        try await household.partner.edit("lunch-1", at: early, by: Person.second.id) { $0.amountVND = 70_000 }
        await (ownerSyncsFirst ? household.owner : household.partner).sync()
        try await household.settle()
        #expect(try await household.partner.expense("lunch-1").amountVND == 90_000)
        #expect(try await household.partner.expense("lunch-1").updatedBy == Person.first.id)
    }

    @Test func amountAndForeignAmountStayTogether() async throws {
        try await household.connect([lunch()])
        let yen = OriginalAmount(amount: 1_000, currency: "JPY", rate: 170, rateDay: TestData.day("2026-12-25"))
        try await household.owner.edit("lunch-1", at: early, by: Person.first.id) {
            $0.amountVND = 170_000
            $0.original = yen
        }
        try await household.partner.edit("lunch-1", at: late, by: Person.second.id) { $0.amountVND = 60_000 }
        try await household.settle()
        let result = try await household.owner.expense("lunch-1")
        #expect(result.amountVND == 60_000)
        #expect(result.original == nil)
    }

    @Test func editAndDeleteKeepsTheEditInRecentlyDeleted() async throws {
        try await household.connect([lunch()])
        try await household.owner.edit("lunch-1", at: early, by: Person.first.id) { $0.deletedAt = early }
        try await household.partner.edit("lunch-1", at: late, by: Person.second.id) { $0.amountVND = 99_000 }
        try await household.settle()
        let result = try await household.partner.expense("lunch-1")
        #expect(result.deletedAt == early)
        #expect(result.amountVND == 99_000)
        try await household.partner.edit("lunch-1", at: late.addingTimeInterval(1), by: Person.second.id) { $0.deletedAt = nil }
        try await household.settle()
        #expect(try await household.owner.expense("lunch-1").deletedAt == nil)
    }

    @Test func sameFixedCostFromBothPhonesIsOneExpense() async throws {
        try await household.connect()
        var mine = lunch("net_2026-12", 200_000)
        mine.fixedCostId = "net"
        var theirs = mine
        theirs.enteredBy = Person.second.id
        try await household.owner.repository.save([.addExpense(mine)])
        try await household.partner.repository.save([.addExpense(theirs)])
        try await household.partner.edit("net_2026-12", at: late, by: Person.second.id) { $0.amountVND = 210_000 }
        try await household.settle()
        #expect(try await household.owner.ledger.expenses.count == 1)
        #expect(try await household.owner.expense("net_2026-12").amountVND == 210_000)
    }

    @Test func newFixedExpenseDoesNotReplaceADeletedOne() async throws {
        try await household.connect()
        try await household.owner.repository.save([.addExpense(lunch("net_2026-12"))])
        try await household.owner.edit("net_2026-12", at: early, by: Person.first.id) { $0.deletedAt = early }
        await household.owner.sync()
        var copy = lunch("net_2026-12")
        copy.updatedAt = copy.createdAt
        try await household.partner.repository.save([.addExpense(copy)])
        try await household.settle()
        #expect(try await household.partner.expense("net_2026-12").deletedAt == early)
    }

    @Test func categoriesNamesFixedCostsAndSettingsSync() async throws {
        try await household.connect()
        let lunch = try #require(CategoryDefaults.all.first { $0.id == "lunch" })
        var renamed = lunch
        renamed.name = "Cơm trưa"
        var recolored = lunch
        recolored.color = .red
        let cost = FixedCost(id: "net", categoryId: "internet", memo: "Wifi", prices: [.init(from: YearMonth(year: 2026, month: 1), amountVND: 200_000)],
                             dayOfMonth: 5, start: TestData.day("2026-01-05"), end: TestData.day("2027-01-05"), createsAfter: TestData.day("2026-12-01"))
        try await household.owner.repository.save([.putCategory(renamed), .putFixedCost(cost), .setMajorLimit(5_000_000)])
        try await household.partner.repository.save([.putCategory(recolored), .putPerson(Person(id: Person.second.id, name: "Binh"))])
        try await household.settle()
        let ledger = try await household.partner.ledger
        let category = try #require(ledger.categories.first { $0.id == "lunch" })
        #expect(category.name == "Cơm trưa")
        #expect(category.color == .red)
        #expect(ledger.fixedCosts == [cost])
        #expect(ledger.majorLimit == 5_000_000)
        #expect(try await household.owner.ledger.people.map(\.name) == ["Person 1", "Binh"])
    }

    @Test func largeHistoryArrivesComplete() async throws {
        let history = (0..<1_200).map { lunch("old-\($0)", 1_000 + $0) }
        try await household.connect(history)
        try await household.settle()
        #expect(try await household.partner.ledger.expenses.count == 1_200)
        #expect(try await household.partner.ledger.expenses.reduce(0) { $0 + $1.amountVND } == history.reduce(0) { $0 + $1.amountVND })
    }

    @Test func namesAndSettingsAreSentBeforeExpenses() async throws {
        try await household.owner.repository.save([.addExpense(lunch("a"))])
        try await household.owner.repository.startAsOwner(personId: Person.first.id)
        let names = try await household.owner.repository.pendingNames
        #expect(names.first == "HouseholdSettings:settings")
        #expect(Array(names[1...2]) == ["Person:person-1", "Person:person-2"])
        #expect(names.last == "Expense:a")
    }

    @Test func pendingChangesSurviveARestart() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let first = LocalLedgerRepository(directory: directory)
        try await first.startAsOwner(personId: Person.first.id)
        try await first.save([.addExpense(lunch())])
        let second = LocalLedgerRepository(directory: directory)
        let count = try await second.pendingNames.count
        #expect(try await count == second.load().syncItems.count)
        #expect(try await second.pendingNames.contains("Expense:lunch-1"))
    }

    @Test func editDuringSendingIsSentLater() async throws {
        try await household.connect([lunch()])
        let repository = household.owner.repository
        try await household.owner.edit("lunch-1", at: early, by: Person.first.id) { $0.amountVND = 90_000 }
        let sent = try await repository.records(named: ["Expense:lunch-1"])
        try await household.owner.edit("lunch-1", at: late, by: Person.first.id) { $0.amountVND = 95_000 }
        try await repository.finishSending(sent)
        #expect(try await repository.pendingNames == ["Expense:lunch-1"])
        try await household.settle()
        #expect(try await household.partner.expense("lunch-1").amountVND == 95_000)
    }

    @Test func editOfAnOldCopyKeepsWhatJustArrived() async throws {
        try await household.connect([lunch()])
        let old = try await household.owner.expense("lunch-1")
        try await household.partner.edit("lunch-1", at: early, by: Person.second.id) { $0.memo = "Bún" }
        await household.partner.sync()
        await household.owner.sync()
        var changed = old
        changed.amountVND = 91_000
        changed.updatedAt = late
        try await household.owner.repository.save([.updateExpense(from: old, to: changed)])
        try await household.settle()
        #expect(try await household.partner.expense("lunch-1").memo == "Bún")
        #expect(try await household.partner.expense("lunch-1").amountVND == 91_000)
    }

    @Test func restoredBackupReachesTheOtherPhoneAndDeletesNothing() async throws {
        try await household.connect([lunch("kept"), lunch("new")])
        var backup = Ledger.initial
        backup.expenses = [lunch("kept", 50_000)]
        backup.categories.removeAll { $0.id == "maid" }
        try await household.owner.repository.save([.replaceAll(backup)])
        try await household.settle()
        #expect(try await household.partner.expense("kept").amountVND == 50_000)
        #expect(try await household.partner.expense("new").deletedAt != nil)
        #expect(try await household.partner.ledger.categories.first { $0.id == "maid" }?.isArchived == true)
        #expect(try await household.partner.ledger.householdOwnerId == Person.first.id)
    }

    @Test func partnerKeepsTheDataWhenSharingEnds() async throws {
        try await household.connect([lunch()])
        try household.owner.cloud.server.removePartner()
        await household.partner.sync()
        let summary = try await household.partner.repository.summary
        #expect(summary.role == nil)
        #expect(summary.problem == .sharingEnded)
        #expect(try await household.partner.ledger.expenses.count == 1)
    }

    @Test func stoppingAndStartingAgainAsOwnerKeepsBothSides() async throws {
        try await household.connect([lunch()])
        try await household.owner.repository.stopSync()
        try await household.owner.edit("lunch-1", at: late, by: Person.first.id) { $0.amountVND = 92_000 }
        try await household.partner.repository.save([.addExpense(lunch("partner"))])
        await household.partner.sync()
        try await household.owner.repository.startAsOwner(personId: Person.first.id)
        try await household.settle()
        #expect(try await household.partner.expense("lunch-1").amountVND == 92_000)
        #expect(try await household.owner.ledger.expenses.count == 2)
    }

    @Test func invitationWorksOnlyOnce() async throws {
        try await household.connect()
        await #expect(throws: HouseholdCloudError.noInvitation) { _ = try await household.partner.cloud.accept(.simulated) }
    }

    @Test(arguments: [42, 7, 1_234, 99, 2_026] as [UInt64])
    func manyRandomEditsEndTheSameOnBothPhones(seed: UInt64) async throws {
        try await household.connect((0..<8).map { lunch("e\($0)") })
        var random = SeededRandom(seed: seed)
        for step in 0..<150 {
            let isOwner = Bool.random(using: &random)
            let phone = isOwner ? household.owner : household.partner
            let person = isOwner ? Person.first.id : Person.second.id
            let date = TestData.now.addingTimeInterval(Double(step) + 300)
            let choice = Int.random(in: 0..<6, using: &random)
            try await phone.edit("e\(Int.random(in: 0..<8, using: &random))", at: date, by: person) { expense in
                switch choice {
                case 0: expense.amountVND = 1_000 * (step + 1)
                case 1: expense.memo = "memo \(step)"
                case 2: expense.deletedAt = date
                case 3: expense.deletedAt = nil
                case 4: expense.categoryId = "dinner"
                default: expense.paidBy = person
                }
            }
            if Int.random(in: 0..<4, using: &random) == 0 { await phone.sync() }
        }
        try await household.settle()
    }
}

private struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 31)
    }
}
