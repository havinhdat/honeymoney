import Foundation
import Observation

@Observable
final class LedgerStore {
    enum Phase: Equatable {
        case loading
        case ready
        case failed(LedgerError)
    }

    private(set) var phase = Phase.loading
    private(set) var ledger = Ledger.initial
    private(set) var expenses: [Expense] = []
    private(set) var deletedExpenses: [Expense] = []
    private(set) var today: Day
    private(set) var lastDeleted: Expense?
    private(set) var samePurchaseIds: Set<String> = []
    var saveFailed = false
    var openSheets = 0

    var ownerId: String {
        didSet { defaults?.set(ownerId, forKey: Self.ownerKey) }
    }

    var currency: String {
        didSet { defaults?.set(currency, forKey: Self.currencyKey) }
    }

    let rates: any RateSource
    let sync: HouseholdSync?
    let backup: AutomaticBackup?
    let recovery: StartRecovery?

    private static let ownerKey = "ownerId"
    private static let currencyKey = "currency"

    @ObservationIgnored private let repository: any LedgerRepository
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private let now: () -> Date

    init(
        repository: any LedgerRepository,
        rates: any RateSource,
        sync: HouseholdSync? = nil,
        backup: AutomaticBackup? = nil,
        recovery: StartRecovery? = nil,
        defaults: UserDefaults? = nil,
        calendar: @autoclosure @escaping () -> Calendar = .localGregorian,
        now: @escaping () -> Date = { Date() }
    ) {
        self.repository = repository
        self.rates = rates
        self.sync = sync
        self.backup = backup
        self.recovery = recovery
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        today = Day(now(), calendar: calendar())
        ownerId = defaults?.string(forKey: Self.ownerKey) ?? Person.first.id
        currency = defaults?.string(forKey: Self.currencyKey) ?? Money.vnd
    }

    var people: [Person] {
        ledger.people
    }

    var categories: [Category] {
        ledger.categories.filter { !$0.isArchived }.sorted { $0.order < $1.order }
    }

    var fixedCosts: [FixedCost] {
        ledger.fixedCosts.filter { $0.archivedAt == nil }
    }

    var waitingBills: [FixedCostOccurrence] {
        FixedCostSchedule.missing(costs: ledger.fixedCosts.filter(\.asksForAmount), existingIds: allExpenseIds, through: today)
    }

    func category(_ id: String) -> Category? {
        ledger.categories.first { $0.id == id }
    }

    var needsNames: Bool {
        ledger.people.contains { $0.realName == nil }
    }

    func personName(_ id: String?) -> String? {
        id.flatMap { id in ledger.people.first { $0.id == id }?.name }
    }

    func load() async {
        phase = .loading
        do {
            show(try await repository.load())
            await sync?.readSummary()
            phase = .ready
            sync?.follow(self)
            await refreshDay()
        } catch let error as LedgerError {
            phase = .failed(error)
        } catch {
            phase = .failed(.unreadable)
        }
    }

    func recoverPrevious() async {
        do {
            await replaceAll(with: try await repository.loadPrevious())
        } catch {
            phase = .failed(.noPreviousCopy)
        }
    }

    func refreshDay() async {
        today = Day(now(), calendar: calendar())
        guard phase == .ready, sync?.summary.hasAllData ?? true else { return }
        let due = FixedCostSchedule.missing(
            costs: ledger.fixedCosts.filter { !$0.asksForAmount },
            existingIds: allExpenseIds,
            through: today
        )
        let changes = due.compactMap { occurrence -> LedgerChange? in
            guard let amount = occurrence.fixedCost.amount(in: occurrence.month) else { return nil }
            return .addExpense(FixedCostSchedule.expense(for: occurrence, amountVND: amount, enteredBy: ownerId, now: now()))
        }
        await save(changes)
    }

    var canBackUp: Bool {
        phase == .ready && !ledger.expenses.isEmpty && sync?.summary.hasAllData ?? true
    }

    func backUpIfDue() async {
        guard phase == .ready else { return }
        if let recovery {
            await recovery.check(self)
            guard recovery.hasStarted else {
                await backup?.refresh()
                return
            }
        }
        guard canBackUp else { return }
        await backup?.backUpIfDue(ledger, on: today)
    }

    func backUpNow() async {
        guard canBackUp else { return }
        await backup?.backUpNow(ledger, on: today)
    }

    func showReceivedChanges(startsMissingCosts: Bool) async {
        guard phase == .ready, let latest = try? await repository.load() else { return }
        if latest != ledger { show(latest) }
        if startsMissingCosts { await refreshDay() }
    }

    @discardableResult
    func add(_ draft: ExpenseDraft, categoryId: String) async -> Expense? {
        guard let amountVND = draft.amountVND, amountVND > 0, draft.day <= today else { return nil }
        var expense = Expense(
            amountVND: amountVND,
            day: draft.day,
            categoryId: categoryId,
            memo: draft.memo.trimmingCharacters(in: .whitespacesAndNewlines),
            paidBy: draft.paidBy,
            enteredBy: ownerId,
            original: draft.original,
            createdAt: now()
        )
        if let choice = draft.majorChoice {
            expense.chooseMajor(choice)
        } else {
            expense.applyMajorLimit(ledger.majorLimit)
        }
        return await save([.addExpense(expense)]) ? expense : nil
    }

    @discardableResult
    func update(_ expense: Expense, with draft: ExpenseDraft, categoryId: String) async -> Bool {
        guard let amountVND = draft.amountVND, amountVND > 0, draft.day <= today else { return false }
        let latest = current(expense)
        var changed = expense
        changed.amountVND = amountVND
        changed.original = draft.original
        changed.day = draft.day
        changed.categoryId = categoryId
        changed.memo = draft.memo.trimmingCharacters(in: .whitespacesAndNewlines)
        changed.paidBy = draft.paidBy
        if let choice = draft.majorChoice {
            changed.chooseMajor(choice)
        } else {
            changed.applyMajorLimit(ledger.majorLimit)
        }
        let merged = ThreeWayMerge(base: expense, local: changed, remote: latest, isLocalLater: true).merged
        return await write(merged, over: latest)
    }

    @discardableResult
    func delete(_ expense: Expense) async -> Bool {
        let expense = current(expense)
        var changed = expense
        changed.deletedAt = now()
        guard await write(changed, over: expense) else { return false }
        lastDeleted = changed
        return true
    }

    func forgetLastDeleted() {
        lastDeleted = nil
    }

    @discardableResult
    func restore(_ expense: Expense) async -> Bool {
        let expense = current(expense)
        var changed = expense
        changed.deletedAt = nil
        guard await write(changed, over: expense) else { return false }
        if lastDeleted?.id == expense.id { lastDeleted = nil }
        return true
    }

    @discardableResult
    func payBill(_ occurrence: FixedCostOccurrence, amountVND: Int) async -> Bool {
        await write(bill: FixedCostSchedule.expense(for: occurrence, amountVND: amountVND, enteredBy: ownerId, now: now()))
    }

    @discardableResult
    func skipBill(_ occurrence: FixedCostOccurrence) async -> Bool {
        var skipped = FixedCostSchedule.expense(for: occurrence, amountVND: 0, enteredBy: ownerId, now: now())
        skipped.deletedAt = now()
        return await write(bill: skipped)
    }

    @discardableResult
    func reopenBill(_ occurrence: FixedCostOccurrence) async -> Bool {
        await write(bill: FixedCostSchedule.expense(for: occurrence, amountVND: 0, enteredBy: ownerId, now: now()))
    }

    func lastAmount(of cost: FixedCost) -> Int? {
        expenses.first { $0.fixedCostId == cost.id }?.amountVND
            ?? expenses.first { $0.categoryId == cost.categoryId }?.amountVND
    }

    @discardableResult
    func put(_ category: Category, editedFrom original: Category? = nil) async -> Bool {
        guard let original, let latest = self.category(category.id) else { return await save([.putCategory(category)]) }
        return await save([.putCategory(ThreeWayMerge(base: original, local: category, remote: latest, isLocalLater: true).merged)])
    }

    @discardableResult
    func reorder(_ categories: [Category]) async -> Bool {
        await save(categories.enumerated().compactMap { index, category in
            guard var moved = self.category(category.id), moved.order != index else { return nil }
            moved.order = index
            return .putCategory(moved)
        })
    }

    @discardableResult
    func setArchived(_ isArchived: Bool, category: Category) async -> Bool {
        var changed = category
        changed.archivedAt = isArchived ? now() : nil
        return await put(changed, editedFrom: category)
    }

    @discardableResult
    func put(_ cost: FixedCost, editedFrom original: FixedCost? = nil) async -> Bool {
        var edited = cost
        if let original, let latest = ledger.fixedCosts.first(where: { $0.id == cost.id }) {
            edited = ThreeWayMerge(base: original, local: cost, remote: latest, isLocalLater: true).merged
        }
        edited.isEditedByUser = true
        guard await save([.putFixedCost(edited)]) else { return false }
        await refreshDay()
        return true
    }

    @discardableResult
    func archive(_ cost: FixedCost) async -> Bool {
        var changed = ledger.fixedCosts.first { $0.id == cost.id } ?? cost
        changed.archivedAt = now()
        return await save([.putFixedCost(changed)])
    }

    @discardableResult
    func put(_ person: Person) async -> Bool {
        await save([.putPerson(person)])
    }

    @discardableResult
    func setMajorLimit(_ limit: Int) async -> Bool {
        await save([.setMajorLimit(limit)])
    }

    func planImport(_ text: String) async throws -> MoneyNoteImport {
        try await MoneyNoteImport.make(text: text, ledger: ledger, today: today, now: now())
    }

    @discardableResult
    func apply(_ plan: MoneyNoteImport) async -> Bool {
        await save(plan.changes)
    }

    @discardableResult
    func replaceAll(with ledger: Ledger) async -> Bool {
        guard await save([.replaceAll(ledger)]) else { return false }
        await sync?.readSummary()
        phase = .ready
        sync?.follow(self)
        if !ledger.people.contains(where: { $0.id == ownerId }), let first = ledger.people.first {
            ownerId = first.id
        }
        await refreshDay()
        return true
    }

    func restoreKeepingNewItems(_ backup: Ledger) async -> Bool {
        let expenses = Set(backup.expenses.map(\.id))
        let categories = Set(backup.categories.map(\.id))
        let costs = Set(backup.fixedCosts.map(\.id))
        let new = ledger.categories.filter { !categories.contains($0.id) }.map(LedgerChange.putCategory)
            + ledger.fixedCosts.filter { !costs.contains($0.id) }.map(LedgerChange.putFixedCost)
            + ledger.expenses.filter { !expenses.contains($0.id) }.map(LedgerChange.addExpense)
        guard await save([.replaceAll(backup)] + new) else { return false }
        await refreshDay()
        return true
    }

    private var allExpenseIds: Set<String> {
        Set(ledger.expenses.lazy.filter { $0.fixedCostId != nil && !($0.amountVND == 0 && $0.deletedAt == nil) }.map(\.id))
    }

    private func current(_ expense: Expense) -> Expense {
        ledger.expenses.first { $0.id == expense.id } ?? expense
    }

    private func write(bill: Expense) async -> Bool {
        guard let known = ledger.expenses.first(where: { $0.id == bill.id }) else {
            return await save([.addExpense(bill)])
        }
        var changed = known
        changed.amountVND = bill.amountVND
        changed.deletedAt = bill.deletedAt
        return await write(changed, over: known)
    }

    private func write(_ changed: Expense, over expense: Expense) async -> Bool {
        var stamped = changed
        stamped.updatedAt = now()
        stamped.updatedBy = ownerId
        return await save([.updateExpense(from: expense, to: stamped)])
    }

    @discardableResult
    private func save(_ changes: [LedgerChange]) async -> Bool {
        guard !changes.isEmpty else { return true }
        do {
            try await repository.save(changes)
            show(try await repository.load())
            sync?.sendSoon()
            return true
        } catch {
            saveFailed = true
            return false
        }
    }

    private func show(_ ledger: Ledger) {
        self.ledger = ledger
        let sorted = ledger.expenses.sorted {
            $0.day == $1.day
                ? ($0.createdAt == $1.createdAt ? $0.id > $1.id : $0.createdAt > $1.createdAt)
                : $0.day > $1.day
        }
        expenses = sorted.filter { $0.deletedAt == nil && $0.amountVND > 0 }
        samePurchaseIds = SamePurchase.ids(in: expenses)
        deletedExpenses = sorted
            .filter { $0.deletedAt != nil && $0.amountVND > 0 }
            .sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
    }
}
