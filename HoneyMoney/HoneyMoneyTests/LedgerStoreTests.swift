import Foundation
import Testing
@testable import HoneyMoney

private nonisolated struct NoRates: RateSource {
    func rate(for currency: String, on day: Day) async throws -> ExchangeRate {
        throw RateError.unavailable
    }
}

private final class TestClock {
    var date = Day(year: 2026, month: 12, day: 25).date(in: .utcGregorian)
}

struct LedgerStoreTests {
    private let clock = TestClock()

    private func makeStore(_ repository: InMemoryLedgerRepository = InMemoryLedgerRepository()) async -> LedgerStore {
        let clock = clock
        let store = LedgerStore(repository: repository, rates: NoRates(), calendar: .utcGregorian, now: { clock.date })
        await store.load()
        return store
    }

    private func draft(_ text: String, in store: LedgerStore) -> ExpenseDraft {
        var draft = ExpenseDraft(day: store.today, paidBy: store.ownerId)
        draft.amountText = text
        return draft
    }

    @Test func addsAnExpenseWithDefaults() async throws {
        let store = await makeStore()
        await store.add(draft("82.5", in: store), categoryId: "lunch")
        let expense = try #require(store.expenses.first)
        #expect(expense.amountVND == 82_500)
        #expect(expense.day == TestData.day("2026-12-25"))
        #expect(expense.paidBy == Person.first.id)
        #expect(expense.enteredBy == Person.first.id)
        #expect(!expense.isMajor)
    }

    @Test(arguments: ["", "0", "abc"])
    func emptyOrZeroAmountIsNotAdded(text: String) async {
        let store = await makeStore()
        #expect(await store.add(draft(text, in: store), categoryId: "lunch") == nil)
        #expect(store.expenses.isEmpty)
    }

    @Test func enteringForTheOtherPersonKeepsWhoEntered() async throws {
        let store = await makeStore()
        var draft = draft("10", in: store)
        draft.paidBy = Person.second.id
        await store.add(draft, categoryId: "lunch")
        let expense = try #require(store.expenses.first)
        #expect(expense.paidBy == Person.second.id)
        #expect(expense.enteredBy == Person.first.id)
    }

    @Test func foreignExpenseIsStoredInVNDWithTheOriginal() async throws {
        let store = await makeStore()
        var draft = draft("1500", in: store)
        draft.currency = "JPY"
        #expect(draft.needsRate)
        #expect(await store.add(draft, categoryId: "lunch") == nil)
        draft.rate = ExchangeRate(currency: "JPY", rate: 160, day: store.today)
        await store.add(draft, categoryId: "lunch")
        let expense = try #require(store.expenses.first)
        #expect(expense.amountVND == 240_000)
        #expect(expense.original?.amount == 1500)
        #expect(expense.original?.currency == "JPY")
    }

    @Test func openingAndSavingAnExpenseDoesNotChangeItsMoney() async throws {
        let store = await makeStore()
        var foreign = draft("12.34", in: store)
        foreign.currency = "USD"
        foreign.rate = ExchangeRate(currency: "USD", rate: 25_811, day: store.today)
        await store.add(foreign, categoryId: "lunch")
        let before = try #require(store.expenses.first)
        await store.update(before, with: ExpenseDraft(before, locale: Locale(identifier: "vi_VN")), categoryId: before.categoryId)
        let after = try #require(store.expenses.first)
        #expect(after.amountVND == before.amountVND)
        #expect(after.original == before.original)
    }

    @Test func deletedExpenseCanBeRestored() async throws {
        let store = await makeStore()
        let expense = try #require(await store.add(draft("10", in: store), categoryId: "lunch"))
        await store.delete(expense)
        #expect(store.expenses.isEmpty)
        let deleted = try #require(store.deletedExpenses.first)
        await store.restore(deleted)
        #expect(store.expenses.map(\.id) == [expense.id])
    }

    @Test func failedSaveIsReportedAndChangesNothing() async {
        let repository = InMemoryLedgerRepository()
        let store = await makeStore(repository)
        await repository.setFailsToSave(true)
        #expect(await store.add(draft("10", in: store), categoryId: "lunch") == nil)
        #expect(store.saveFailed)
        #expect(store.expenses.isEmpty)
    }

    @Test func fixedCostAppearsWhenItsDayArrives() async {
        let store = await makeStore()
        await store.put(FixedCost(
            categoryId: "internet",
            prices: [.init(from: YearMonth(year: 2026, month: 12), amountVND: 165_000)],
            dayOfMonth: 27,
            start: store.today
        ))
        #expect(store.expenses.isEmpty)
        clock.date = Day(year: 2026, month: 12, day: 27).date(in: .utcGregorian)
        await store.refreshDay()
        await store.refreshDay()
        #expect(store.expenses.map(\.amountVND) == [165_000])
    }

    @Test func deletedFixedExpenseStaysDeleted() async throws {
        let store = await makeStore()
        await store.put(FixedCost(
            categoryId: "internet",
            prices: [.init(from: YearMonth(year: 2026, month: 12), amountVND: 5_000)],
            dayOfMonth: 1,
            start: TestData.day("2026-12-01")
        ))
        await store.delete(try #require(store.expenses.first))
        await store.refreshDay()
        #expect(store.expenses.isEmpty)
    }

    @Test func billWaitsForItsAmount() async throws {
        let store = await makeStore()
        await store.put(FixedCost(categoryId: "water-bill", asksForAmount: true, dayOfMonth: 5, start: TestData.day("2026-11-01")))
        #expect(store.waitingBills.map(\.month.month) == [11, 12])
        #expect(store.expenses.isEmpty)
        await store.payBill(try #require(store.waitingBills.first), amountVND: 90_000)
        await store.skipBill(try #require(store.waitingBills.first))
        #expect(store.waitingBills.isEmpty)
        #expect(store.expenses.map(\.amountVND) == [90_000])
        #expect(store.deletedExpenses.isEmpty)
    }

    @Test func skippedBillCanBeOpenedAgain() async throws {
        let store = await makeStore()
        await store.put(FixedCost(categoryId: "water-bill", asksForAmount: true, dayOfMonth: 5, start: TestData.day("2026-12-01")))
        let bill = try #require(store.waitingBills.first)
        await store.skipBill(bill)
        #expect(store.waitingBills.isEmpty)
        await store.reopenBill(bill)
        #expect(store.waitingBills.map(\.id) == [bill.id])
        #expect(store.expenses.isEmpty)
        await store.payBill(bill, amountVND: 70_000)
        #expect(store.waitingBills.isEmpty)
        #expect(store.expenses.map(\.amountVND) == [70_000])
    }

    @Test func todayFollowsTheTimeZoneOfThePhone() async {
        let clock = TestClock()
        clock.date = Date(timeIntervalSince1970: 1_798_135_200)
        var zone = 7 * 3600
        let store = LedgerStore(
            repository: InMemoryLedgerRepository(),
            rates: NoRates(),
            calendar: {
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = TimeZone(secondsFromGMT: zone) ?? .gmt
                return calendar
            }(),
            now: { clock.date }
        )
        await store.load()
        let before = store.today
        zone = -5 * 3600
        await store.refreshDay()
        #expect(store.today == before.adding(days: -1))
    }

    @Test func deleteWithAnOldCopyKeepsALaterEdit() async throws {
        let store = await makeStore()
        let old = try #require(await store.add(draft("85", in: store), categoryId: "lunch"))
        await store.update(old, with: draft("95", in: store), categoryId: "dinner")
        await store.delete(old)
        let deleted = try #require(store.deletedExpenses.first)
        #expect(deleted.amountVND == 95_000)
        #expect(deleted.categoryId == "dinner")
    }

    @Test func futureExpenseIsNotSaved() async throws {
        let store = await makeStore()
        var future = draft("10", in: store)
        future.day = store.today.adding(days: 1)
        #expect(await store.add(future, categoryId: "lunch") == nil)
        let saved = try #require(await store.add(draft("10", in: store), categoryId: "lunch"))
        #expect(await store.update(saved, with: future, categoryId: "lunch") == false)
        #expect(store.expenses.map(\.day) == [store.today])
    }

    @Test func namesAreNecessaryUntilBothAreReal() async {
        let store = await makeStore()
        #expect(store.needsNames)
        await store.put(Person(id: Person.first.id, name: "Minh"))
        #expect(store.needsNames)
        await store.put(Person(id: Person.second.id, name: "Lan"))
        #expect(!store.needsNames)
        #expect(store.personName(Person.second.id) == "Lan")
    }

    @Test(arguments: ["Me", "Partner", "Person 1"])
    func defaultNameIsNotARealName(name: String) {
        #expect(Person(id: Person.first.id, name: name).realName == nil)
    }
}
