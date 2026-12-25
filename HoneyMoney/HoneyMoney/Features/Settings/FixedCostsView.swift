import SwiftUI

struct FixedCostsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var edited: FixedCost?

    var body: some View {
        let active = store.fixedCosts.filter { $0.isActive(on: store.today) }
        let ended = store.fixedCosts.filter { !$0.isActive(on: store.today) }
        List {
            Section {
                rows(active)
            } footer: {
                if !active.isEmpty {
                    Text("Each month: \(monthlyTotal(active).vndText), without bills that ask for the amount.")
                }
            }
            if !ended.isEmpty {
                Section("Ended") { rows(ended) }
            }
        }
        .overlay {
            if store.fixedCosts.isEmpty {
                ContentUnavailableView("No fixed costs", systemImage: "calendar.badge.clock", description: Text("Add a cost that repeats each month, such as internet or a subscription."))
            }
        }
        .navigationTitle("Fixed costs")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Add fixed cost", systemImage: "plus") {
                edited = FixedCost(
                    categoryId: store.categories.first?.id ?? CategoryDefaults.othersId,
                    dayOfMonth: store.today.day,
                    start: store.today,
                    paidBy: store.ownerId
                )
            }
        }
        .sheet(item: $edited) { FixedCostEditView(cost: $0) }
    }

    private func monthlyTotal(_ costs: [FixedCost]) -> Int {
        costs.filter { !$0.asksForAmount }.reduce(0) { $0 + ($1.amount(in: store.today.yearMonth) ?? 0) }
    }

    private func rows(_ costs: [FixedCost]) -> some View {
        ForEach(costs.sorted { ($0.dayOfMonth, $0.id) < ($1.dayOfMonth, $1.id) }) { cost in
            Button {
                edited = cost
            } label: {
                FixedCostRow(cost: cost)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }
}

private struct FixedCostRow: View {
    @Environment(LedgerStore.self) private var store
    let cost: FixedCost

    var body: some View {
        HStack {
            CategoryIcon(category: store.category(cost.categoryId))
            VStack(alignment: .leading) {
                Text(cost.memo.isEmpty ? store.category(cost.categoryId)?.name ?? "" : cost.memo)
                Text(schedule)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if cost.asksForAmount {
                Text("Asks")
                    .foregroundStyle(.secondary)
            } else {
                Text((cost.amount(in: store.today.yearMonth) ?? 0).vndText)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var schedule: String {
        let end = cost.end.map { $0.date.formatted(date: .abbreviated, time: .omitted) }
        if let next = FixedCostSchedule.nextDay(of: cost, after: store.today) {
            let nextText = next.date.formatted(.dateTime.day().month(.abbreviated))
            guard let end else { return String(localized: "Next: \(nextText)") }
            return String(localized: "Next: \(nextText), ends \(end)")
        }
        return end.map { String(localized: "Ends \($0)") } ?? ""
    }
}

#Preview {
    NavigationStack { FixedCostsView() }
        .previewStore()
}
