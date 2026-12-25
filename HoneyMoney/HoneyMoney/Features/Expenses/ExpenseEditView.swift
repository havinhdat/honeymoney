import SwiftUI

struct ExpenseEditView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let expense: Expense
    @State private var draft: ExpenseDraft
    @State private var categoryId: String
    @State private var isLoadingRate = false

    init(expense: Expense) {
        self.expense = expense
        _draft = State(initialValue: ExpenseDraft(expense, locale: .current))
        _categoryId = State(initialValue: expense.categoryId)
    }

    private var hasChanges: Bool {
        let saved = ExpenseDraft(expense, locale: .current)
        return categoryId != expense.categoryId || draft.amountText != saved.amountText || draft.currency != saved.currency
            || draft.rate != saved.rate || draft.day != saved.day || draft.paidBy != saved.paidBy
            || draft.memo != saved.memo || draft.majorChoice != saved.majorChoice
    }

    private var isMajor: Binding<Bool> {
        Binding(
            get: {
                draft.majorChoice ?? (expense.fixedCostId == nil && (draft.amountVND ?? 0) >= store.ledger.majorLimit)
            },
            set: { draft.majorChoice = $0 }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                Section {
                    CategoryPicker(categoryId: $categoryId)
                    DatePicker("Date", selection: $draft.day.date, in: ...store.today.date, displayedComponents: .date)
                    PersonPicker(title: "Paid by", personId: $draft.paidBy, emptyTitle: "Not set")
                    TextField("Memo", text: $draft.memo, axis: .vertical)
                        .autocorrectionDisabled()
                    Toggle("Major", isOn: isMajor)
                } footer: {
                    if let name = store.personName(expense.enteredBy) {
                        Text("Entered by \(name)")
                    }
                }
                Section {
                    Button("Delete expense", role: .destructive) {
                        Task {
                            if await store.delete(expense) { dismiss() }
                        }
                    }
                }
            }
            .loadsRate(for: $draft, isLoading: $isLoadingRate)
            .showsSaveErrors(inSheet: true)
            .interactiveDismissDisabled(hasChanges)
            .navigationTitle("Edit expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            if await store.update(expense, with: draft, categoryId: categoryId) { dismiss() }
                        }
                    }
                    .disabled((draft.amountVND ?? 0) <= 0)
                }
            }
        }
    }

    private var amountSection: some View {
        Section {
            TextField("Amount", text: $draft.amountText)
                .font(.title2.bold())
                .keyboardType(.decimalPad)
            CurrencyPicker(currency: $draft.currency)
            if draft.isForeign {
                RateButton(draft: $draft, isLoading: isLoadingRate)
            }
        } footer: {
            if let amount = draft.amountVND {
                Text(amount.vndText)
            } else {
                Text(draft.needsRate ? "This currency needs a rate" : "This amount is not valid")
            }
        }
    }
}

struct CategoryPicker: View {
    @Environment(LedgerStore.self) private var store
    @Binding var categoryId: String

    var body: some View {
        Picker("Category", selection: $categoryId) {
            if let current = store.category(categoryId), current.isArchived {
                Label(current.name, systemImage: current.symbol).tag(current.id)
            }
            ForEach(store.categories) {
                Label($0.name, systemImage: $0.symbol).tag($0.id)
            }
        }
        .pickerStyle(.navigationLink)
    }
}

#Preview {
    ExpenseEditView(expense: Expense(amountVND: 85_000, day: Day(year: 2026, month: 1, day: 5), categoryId: "lunch", createdAt: .now))
        .previewStore()
}
