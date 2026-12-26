import Foundation
import Testing
@testable import HoneyMoney

struct EntryModelTests {
    private let repository = InMemoryLedgerRepository()

    private func make() async -> (EntryModel, LedgerStore) {
        let store = LedgerStore(
            repository: repository,
            rates: FixedRateSource(),
            calendar: .utcGregorian,
            now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
        await store.load()
        return (EntryModel(day: store.today, currency: Money.vnd, paidBy: store.ownerId), store)
    }

    @Test func saveClearsTheAmountAndKeepsTheDay() async {
        let (model, store) = await make()
        let yesterday = store.today.adding(days: -1)
        model.draft.day = yesterday
        model.draft.paidBy = Person.second.id
        model.draft.memo = "Pho"
        model.draft.amountText = "50"
        await model.save(categoryId: "lunch", in: store)
        #expect(store.expenses.first?.day == yesterday)
        #expect(model.draft.amountText.isEmpty)
        #expect(model.draft.memo.isEmpty)
        #expect(model.draft.day == yesterday)
        #expect(model.draft.paidBy == store.ownerId)
    }

    @Test func digitsTypedWhileTheFieldClearsDoNotJoinTheSavedAmount() async {
        let (model, store) = await make()
        model.draft.amountText = "85"
        let tapped = ContinuousClock.now
        await model.save(categoryId: "lunch", in: store)
        for (typed, expected) in [("854", "4"), ("8540", "40")] {
            model.draft.amountText = typed
            model.removeSavedText(now: tapped)
            #expect(model.draft.amountText == expected)
        }
    }

    @Test func nextAmountCanStartWithTheSavedDigits() async {
        let (model, store) = await make()
        model.draft.amountText = "1"
        await model.save(categoryId: "lunch", in: store)
        for typed in ["1", "15", "150"] {
            model.draft.amountText = typed
            model.removeSavedText()
            #expect(model.draft.amountText == typed)
        }
        await model.save(categoryId: "lunch", in: store)
        model.draft.amountText = "1500"
        model.removeSavedText(now: .now + .seconds(1))
        #expect(model.draft.amountText == "1500")
    }

    @Test func failedSaveKeepsTheInput() async {
        let (model, store) = await make()
        await repository.setFailsToSave(true)
        model.draft.amountText = "50"
        model.draft.memo = "Pho"
        await model.save(categoryId: "lunch", in: store)
        #expect(model.draft.amountText == "50")
        #expect(model.draft.memo == "Pho")
        #expect(model.notice == nil)
    }

    @Test func categoryWithoutAmountSavesNothing() async {
        let (model, store) = await make()
        await model.save(categoryId: "lunch", in: store)
        #expect(model.notice == .needsAmount)
        #expect(store.expenses.isEmpty)
    }

    @Test func foreignAmountWithoutRateSavesNothing() async {
        let (model, store) = await make()
        model.draft.currency = "JPY"
        model.draft.amountText = "1500"
        await model.save(categoryId: "lunch", in: store)
        #expect(model.notice == .needsRate)
        #expect(store.expenses.isEmpty)
    }

    @Test func undoMovesTheExpenseToDeleted() async throws {
        let (model, store) = await make()
        model.draft.amountText = "50"
        await model.save(categoryId: "lunch", in: store)
        await model.undo(try #require(store.expenses.first), in: store)
        #expect(store.expenses.isEmpty)
        #expect(store.deletedExpenses.count == 1)
        #expect(model.notice == nil)
    }

    @Test func typedRateIsUsedForOneExpenseOnly() async throws {
        let (model, store) = await make()
        model.draft.currency = "JPY"
        model.draft.rate = ExchangeRate(currency: "JPY", rate: 170, day: store.today)
        model.draft.hasTypedRate = true
        model.draft.amountText = "100"
        await model.save(categoryId: "lunch", in: store)
        #expect(store.expenses.first?.amountVND == 17_000)
        #expect(model.draft.currency == "JPY")
        #expect(!model.draft.hasCurrentRate)
    }

    @Test func dailyRateStaysForTheNextExpense() async throws {
        let (model, store) = await make()
        model.draft.currency = "JPY"
        model.draft.rate = ExchangeRate(currency: "JPY", rate: 160, day: store.today)
        model.draft.rateRequestDay = store.today
        model.draft.amountText = "100"
        await model.save(categoryId: "lunch", in: store)
        #expect(model.draft.hasCurrentRate)
    }
}
