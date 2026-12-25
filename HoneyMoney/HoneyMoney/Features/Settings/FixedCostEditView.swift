import SwiftUI

struct FixedCostEditView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let original: FixedCost
    @State private var cost: FixedCost
    @State private var amountText = ""
    @State private var changeMonth = YearMonth(year: 1, month: 1)
    @State private var isConfirmingDelete = false

    init(cost: FixedCost) {
        original = cost
        _cost = State(initialValue: cost)
    }

    private var isNew: Bool {
        !store.ledger.fixedCosts.contains { $0.id == original.id }
    }

    private var currentAmount: Int? {
        original.amount(in: store.today.yearMonth)
    }

    private var amount: Int? {
        Money.vndFromThousands(amountText).flatMap { $0 > 0 ? $0 : nil }
    }

    private var isPriceChange: Bool {
        !isNew && currentAmount != nil && amount != nil && amount != currentAmount
    }

    private var result: FixedCost? {
        var result = cost
        result.memo = cost.memo.trimmingCharacters(in: .whitespaces)
        if let end = cost.end, end < cost.start { return nil }
        guard !cost.asksForAmount else { return result }
        guard let amount else { return nil }
        if isNew || currentAmount == nil {
            result.prices = [.init(from: cost.start.yearMonth, amountVND: amount)]
        } else if isPriceChange {
            result.setAmount(amount, from: changeMonth)
        }
        return result
    }

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                Section {
                    CategoryPicker(categoryId: $cost.categoryId)
                    TextField("Memo", text: $cost.memo)
                        .autocorrectionDisabled()
                    PersonPicker(title: "Paid by", personId: $cost.paidBy, emptyTitle: "Not set")
                }
                scheduleSection
                if !isNew {
                    Section {
                        Button("Delete fixed cost", role: .destructive) { isConfirmingDelete = true }
                    } footer: {
                        Text("Expenses that it already added stay.")
                    }
                }
            }
            .showsSaveErrors(inSheet: true)
            .interactiveDismissDisabled(cost != original || isPriceChange || (isNew && !amountText.isEmpty))
            .navigationTitle(isNew ? "New fixed cost" : "Fixed cost")
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog("Delete this fixed cost?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    Task {
                        if await store.archive(original) { dismiss() }
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let result else { return }
                        Task {
                            if await store.put(result) { dismiss() }
                        }
                    }
                    .disabled(result == nil)
                }
            }
            .onAppear {
                guard amountText.isEmpty else { return }
                changeMonth = store.today.yearMonth.adding(months: 1)
                amountText = currentAmount.map { Money.thousandsText(fromVND: $0, locale: .current) } ?? ""
            }
        }
    }

    private var amountSection: some View {
        Section {
            Toggle("Ask for the amount each month", isOn: $cost.asksForAmount)
            if !cost.asksForAmount {
                TextField("Amount in thousands", text: $amountText)
                    .font(.title2.bold())
                    .keyboardType(.decimalPad)
                if isPriceChange {
                    Picker("New amount from", selection: $changeMonth) {
                        ForEach(0..<13, id: \.self) { offset in
                            let month = store.today.yearMonth.adding(months: offset)
                            Text(month.title).tag(month)
                        }
                    }
                }
            }
        } footer: {
            if cost.asksForAmount {
                Text("Use this for bills such as water. The Add screen reminds you on the day.")
            } else {
                Text(amount?.vndText ?? "")
            }
        }
    }

    private var scheduleSection: some View {
        Section {
            Picker("Day of the month", selection: $cost.dayOfMonth) {
                ForEach(1...31, id: \.self) { Text($0.formatted()).tag($0) }
            }
            DatePicker("Start", selection: $cost.start.date, displayedComponents: .date)
            Toggle("Has an end", isOn: hasEnd)
            if cost.end != nil {
                DatePicker("End", selection: end.date, displayedComponents: .date)
            }
            Toggle("Move a weekend to Monday", isOn: $cost.movesWeekendToMonday)
        } footer: {
            let count = pastCount
            if count > 0 {
                Text("Save adds ^[\(count) past expense](inflect: true).")
            }
        }
    }

    private var pastCount: Int {
        let existing = Set(store.ledger.expenses.lazy.filter { $0.fixedCostId == original.id }.map(\.id))
        return cost.asksForAmount ? 0 : FixedCostSchedule.missing(costs: [cost], existingIds: existing, through: store.today).count
    }

    private var hasEnd: Binding<Bool> {
        Binding(
            get: { cost.end != nil },
            set: { cost.end = $0 ? max(store.today, cost.start).adding(days: 365) : nil }
        )
    }

    private var end: Binding<Day> {
        Binding(get: { cost.end ?? store.today }, set: { cost.end = $0 })
    }
}

#Preview {
    FixedCostEditView(cost: FixedCost(categoryId: "internet", dayOfMonth: 5, start: Day(year: 2026, month: 1, day: 5)))
        .previewStore()
}
