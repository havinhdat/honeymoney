import SwiftUI

extension LedgerStore {
    static var preview: LedgerStore {
        let day = Day(Date(), calendar: .localGregorian)
        return LedgerStore(repository: InMemoryLedgerRepository(ledger: .sample(today: day)), rates: FixedRateSource())
    }
}

extension Ledger {
    static func sample(today: Day) -> Ledger {
        var ledger = Ledger.initial
        ledger.people = [Person(id: Person.first.id, name: "An"), Person(id: Person.second.id, name: "Binh")]
        let daily: [(category: String, amount: Int, step: Int)] = [
            ("breakfast", 35_000, 1), ("lunch", 65_000, 1), ("dinner", 120_000, 2), ("transportation", 45_000, 2),
            ("supermarket", 310_000, 5), ("restaurant", 480_000, 9), ("general-shopping", 250_000, 11),
            ("clothes", 750_000, 26), ("entertainment", 220_000, 13), ("gas", 400_000, 17)
        ]
        let created = Date(timeIntervalSince1970: 0)
        for offset in 0..<400 {
            for (index, item) in daily.enumerated() where offset.isMultiple(of: item.step) {
                ledger.expenses.append(Expense(
                    id: "sample-\(offset)-\(index)",
                    amountVND: item.amount + (offset * 7 + index * 3) % 9 * 5_000,
                    day: today.adding(days: -offset),
                    categoryId: item.category,
                    paidBy: (offset + index).isMultiple(of: 3) ? Person.second.id : Person.first.id,
                    enteredBy: Person.first.id,
                    createdAt: created
                ))
            }
        }
        ledger.expenses.append(Expense(
            id: "sample-major",
            amountVND: 32_000_000,
            day: today.adding(days: -40),
            categoryId: "holiday",
            memo: "Da Lat",
            paidBy: Person.first.id,
            isMajor: true,
            createdAt: created
        ))
        ledger.fixedCosts = [
            FixedCost(
                id: "sample-internet",
                categoryId: "internet",
                prices: [.init(from: today.yearMonth.adding(months: -3), amountVND: 200_000)],
                dayOfMonth: 5,
                start: today.yearMonth.adding(months: -3).firstDay,
                paidBy: Person.first.id
            ),
            FixedCost(
                id: "sample-water",
                categoryId: "water-bill",
                asksForAmount: true,
                dayOfMonth: 1,
                start: today.yearMonth.firstDay
            )
        ]
        return ledger
    }
}

private struct PreviewStore: ViewModifier {
    @State private var store = LedgerStore.preview

    func body(content: Content) -> some View {
        Group {
            if store.phase == .ready { content } else { ProgressView() }
        }
        .environment(store)
        .task { await store.load() }
    }
}

extension View {
    func previewStore() -> some View {
        modifier(PreviewStore())
    }
}
