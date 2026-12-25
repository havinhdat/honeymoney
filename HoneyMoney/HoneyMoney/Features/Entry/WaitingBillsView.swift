import SwiftUI

struct WaitingBillsView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var skipped: FixedCostOccurrence?

    var body: some View {
        NavigationStack {
            List {
                ForEach(store.waitingBills) { bill in
                    BillRow(bill: bill) { skipped = bill }
                }
                if let skipped {
                    HStack {
                        Text("Skipped \(store.category(skipped.fixedCost.categoryId)?.name ?? "")")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Undo") {
                            Task {
                                if await store.reopenBill(skipped) { self.skipped = nil }
                            }
                        }
                    }
                }
            }
            .showsSaveErrors(inSheet: true)
            .overlay {
                if store.waitingBills.isEmpty && skipped == nil {
                    ContentUnavailableView("No bills waiting", systemImage: "checkmark.circle")
                }
            }
            .navigationTitle("Bills")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct BillRow: View {
    @Environment(LedgerStore.self) private var store
    let bill: FixedCostOccurrence
    let onSkipped: () -> Void
    @State private var amountText = ""

    private var amount: Int? {
        Money.vndFromThousands(amountText).flatMap { $0 > 0 ? $0 : nil }
    }

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                CategoryIcon(category: store.category(bill.fixedCost.categoryId))
                VStack(alignment: .leading) {
                    Text(bill.fixedCost.memo.isEmpty ? store.category(bill.fixedCost.categoryId)?.name ?? "" : bill.fixedCost.memo)
                    Text(bill.day.title(today: store.today))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                TextField(placeholder, text: $amountText)
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityLabel("Amount in thousand VND")
            }
            HStack {
                Text(amount?.vndText ?? lastText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Skip") {
                    Task {
                        if await store.skipBill(bill) { onSkipped() }
                    }
                }
                .accessibilityHint("Leaves out this month")
                Button("Save") {
                    guard let amount else { return }
                    Task { await store.payBill(bill, amountVND: amount) }
                }
                .buttonStyle(.borderedProminent)
                .disabled(amount == nil)
            }
            .buttonStyle(.bordered)
        }
    }

    private var placeholder: String {
        store.lastAmount(of: bill.fixedCost).map { Money.thousandsText(fromVND: $0, locale: .current) } ?? "0"
    }

    private var lastText: String {
        store.lastAmount(of: bill.fixedCost).map { String(localized: "Last time: \($0.vndText)") } ?? ""
    }
}

#Preview {
    WaitingBillsView()
        .previewStore()
}
