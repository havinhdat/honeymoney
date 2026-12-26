import SwiftUI

struct ExpenseRow: View {
    @Environment(LedgerStore.self) private var store
    let expense: Expense
    var showsDay = false

    var body: some View {
        HStack {
            CategoryIcon(category: store.category(expense.categoryId))
            AmountRow {
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.category(expense.categoryId)?.name ?? String(localized: "Unknown category"))
                    if !details.isEmpty {
                        Text(details)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    if store.samePurchaseIds.contains(expense.id) {
                        Text("Entered by both?")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
            } amount: {
                HStack(spacing: 4) {
                    if expense.isMajor {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Major")
                    }
                    Text(expense.amountVND.vndText)
                        .monospacedDigit()
                }
                if let original = expense.original {
                    Text(original.amount.currencyText(original.currency))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var details: String {
        [
            showsDay ? expense.day.title(today: store.today) : nil,
            store.personName(expense.paidBy),
            expense.memo.isEmpty ? nil : expense.memo
        ]
        .compactMap(\.self)
        .joined(separator: " · ")
    }
}

struct EditableExpenseRows: View {
    @Environment(LedgerStore.self) private var store
    let expenses: [Expense]
    var showsDay = false
    @Binding var edited: Expense?

    var body: some View {
        ForEach(expenses) { expense in
            Button {
                edited = expense
            } label: {
                ExpenseRow(expense: expense, showsDay: showsDay)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the expense")
            .swipeActions(edge: .trailing) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    Task { await store.delete(expense) }
                }
            }
            .swipeActions(edge: .leading) {
                Button("Edit", systemImage: "pencil") { edited = expense }
                    .tint(.blue)
            }
            .contextMenu {
                Button("Edit", systemImage: "pencil") { edited = expense }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    Task { await store.delete(expense) }
                }
            }
        }
    }
}
