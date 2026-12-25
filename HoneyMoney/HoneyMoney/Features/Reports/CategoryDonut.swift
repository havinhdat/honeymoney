import Charts
import SwiftUI

struct CategoryDonut: View {
    private static let innerRatio = 0.62
    private static let smallestLabeledShare = 0.06

    @Environment(LedgerStore.self) private var store
    let slices: [CategoryTotal]
    let total: Int
    @State private var selectedId: String?

    private var selected: CategoryTotal? {
        slices.first { $0.id == selectedId }
    }

    var body: some View {
        Chart(slices) { slice in
            SectorMark(angle: .value("Amount", slice.amountVND), innerRadius: .ratio(Self.innerRatio), angularInset: 1.5)
                .cornerRadius(4)
                .foregroundStyle(store.category(slice.id)?.color.color ?? .secondary)
                .opacity(selected == nil || selected == slice ? 1 : 0.35)
                .annotation(position: .overlay) {
                    if share(slice) >= Self.smallestLabeledShare {
                        Image(systemName: store.category(slice.id)?.symbol ?? "ellipsis")
                            .font(.footnote)
                            .foregroundStyle(.white)
                    }
                }
                .accessibilityLabel(name(slice))
                .accessibilityValue(slice.amountVND.vndText)
        }
        .onChartTouch(select)
        .accessibilityIdentifier("category-chart")
        .overlay { center.allowsHitTesting(false) }
        .frame(height: 240)
        .padding(.vertical, 8)
        .sensoryFeedback(.selection, trigger: selectedId)
    }

    private var center: some View {
        VStack {
            Text(selected.map(name) ?? String(localized: "Total"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
            Text((selected?.amountVND ?? total).compactVNDText)
                .font(.title2.bold())
                .monospacedDigit()
            if let selected {
                Text(share(selected).formatted(.percent.precision(.fractionLength(0))))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 120)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("category-chart-value")
    }

    private func select(_ touch: ChartTouch, in proxy: ChartProxy) {
        let point = touch.location
        let size = proxy.plotSize
        let distance = hypot(point.x - size.width / 2, point.y - size.height / 2)
        let radius = min(size.width, size.height) / 2
        guard distance >= radius * Self.innerRatio * 0.9, distance <= radius * 1.1,
              let slice = slice(at: proxy.value(atAngle: proxy.angle(at: point), as: Double.self))
        else {
            if case .tap = touch { selectedId = nil }
            return
        }
        switch touch {
        case .tap: selectedId = selectedId == slice.id ? nil : slice.id
        case .hold: selectedId = slice.id
        }
    }

    private func slice(at amount: Double?) -> CategoryTotal? {
        guard let amount else { return nil }
        var sum = 0.0
        return slices.first { slice in
            sum += Double(slice.amountVND)
            return amount <= sum
        }
    }

    private func share(_ slice: CategoryTotal) -> Double {
        total == 0 ? 0 : Double(slice.amountVND) / Double(total)
    }

    private func name(_ slice: CategoryTotal) -> String {
        slice.id == ChartSlices.otherId
            ? String(localized: "All other")
            : store.category(slice.id)?.name ?? String(localized: "Unknown category")
    }
}
