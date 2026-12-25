import Foundation
import Observation

@Observable
final class EntryModel {
    enum Notice: Equatable {
        case saved(Expense)
        case needsAmount
        case needsRate
    }

    var draft: ExpenseDraft
    var isLoadingRate = false
    private(set) var notice: Notice?
    private(set) var rankedCategories: [Category] = []
    private(set) var likelyCategoryIds: Set<String> = []
    private(set) var savedCount = 0
    private(set) var rejectedCount = 0
    private var isSaving = false

    init(day: Day, currency: String, paidBy: String) {
        draft = ExpenseDraft(day: day, currency: currency, paidBy: paidBy)
    }

    func rankCategories(in store: LedgerStore) {
        rankedCategories = CategoryRanking.byRecentUse(store.categories, expenses: store.expenses, today: store.today)
    }

    func refreshLikelyCategories(in store: LedgerStore) {
        likelyCategoryIds = CategoryRanking.likely(for: draft.amountVND ?? 0, expenses: store.expenses)
    }

    func isMajor(in store: LedgerStore) -> Bool {
        draft.majorChoice ?? ((draft.amountVND ?? 0) >= store.ledger.majorLimit)
    }

    func save(categoryId: String, in store: LedgerStore) async {
        guard !isSaving else { return }
        guard let amount = Money.parse(draft.amountText), amount > 0 else {
            reject(.needsAmount)
            return
        }
        guard !draft.needsRate else {
            reject(.needsRate)
            return
        }
        guard let vnd = draft.amountVND, vnd > 0 else {
            reject(.needsAmount)
            return
        }
        isSaving = true
        defer { isSaving = false }
        let submitted = draft
        clearForNext(ownerId: store.ownerId)
        guard let expense = await store.add(submitted, categoryId: categoryId) else {
            if draft.amountText.isEmpty { draft = submitted }
            return
        }
        notice = .saved(expense)
        savedCount += 1
    }

    func undo(_ expense: Expense, in store: LedgerStore) async {
        guard await store.delete(expense) else { return }
        store.forgetLastDeleted()
        notice = nil
    }

    func clearRateNotice() {
        guard notice == .needsRate, !draft.needsRate else { return }
        notice = nil
    }

    func clearOldNotice(in store: LedgerStore) {
        guard case .saved(let expense) = notice, !store.expenses.contains(expense) else { return }
        notice = nil
    }

    func clearNotice() {
        guard !draft.amountText.isEmpty else { return }
        notice = nil
    }

    func startAgain(today: Day, ownerId: String) {
        guard draft.amountText.isEmpty else { return }
        draft.day = today
        draft.paidBy = ownerId
    }

    private func reject(_ reason: Notice) {
        notice = reason
        rejectedCount += 1
    }

    private func clearForNext(ownerId: String) {
        draft.amountText = ""
        draft.memo = ""
        draft.majorChoice = nil
        draft.paidBy = ownerId
        draft.forgetTypedRate()
        likelyCategoryIds = []
    }
}
