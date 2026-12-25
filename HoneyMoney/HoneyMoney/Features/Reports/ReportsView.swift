import SwiftUI

struct ReportsView: View {
    @Environment(LedgerStore.self) private var store
    @State private var scope = ReportScope.everyday
    @State private var personId: String?
    @State private var chosenPeriod: ReportPeriod?

    private static let minimumSwipe: CGFloat = 60

    private var period: ReportPeriod {
        chosenPeriod ?? .month(store.today.yearMonth)
    }

    var body: some View {
        let report = ReportCalculator(expenses: store.expenses, scope: scope, personId: personId)
        NavigationStack {
            List {
                Section {
                    PeriodHeader(period: Binding(get: { period }, set: { chosenPeriod = $0 }), today: store.today)
                        .contentShape(.rect)
                        .simultaneousGesture(periodSwipe)
                    ScopePicker(scope: $scope)
                        .pickerStyle(.segmented)
                }
                .listRowSeparator(.hidden)
                SummarySection(report: report, period: period, swipe: periodSwipe)
                CategorySection(report: report, period: period)
                TrendSection(report: report, period: period)
                PeopleSection(report: report, period: period)
            }
            .navigationTitle("Reports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    ReportFilterMenu(scope: $scope, personId: $personId, showsScope: false)
                }
            }
        }
    }

    private var periodSwipe: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                let width = value.translation.width
                guard abs(width) > Self.minimumSwipe, abs(width) > abs(value.translation.height) * 2 else { return }
                let next = period.moved(by: width < 0 ? 1 : -1)
                guard next.firstDay <= store.today else { return }
                withAnimation { chosenPeriod = next }
            }
    }
}

private struct PeriodHeader: View {
    private enum Unit: Hashable {
        case month, year
    }

    @Binding var period: ReportPeriod
    let today: Day

    private var unit: Binding<Unit> {
        Binding(
            get: {
                switch period {
                case .month: .month
                case .year: .year
                }
            },
            set: { unit in
                switch (unit, period) {
                case (.year, .month(let month)): period = .year(month.year)
                case (.month, .year(let year)):
                    period = .month(min(YearMonth(year: year, month: 12), today.yearMonth))
                default: break
                }
            }
        )
    }

    var body: some View {
        HStack {
            Button("Previous", systemImage: "chevron.left") { period = period.previous }
            Menu {
                Picker("Period", selection: unit) {
                    Text("Month").tag(Unit.month)
                    Text("Year").tag(Unit.year)
                }
            } label: {
                HStack {
                    Text(period.title)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
            }
            .accessibilityHint("Changes between month and year")
            Button("Next", systemImage: "chevron.right") { period = period.moved(by: 1) }
                .disabled(period.moved(by: 1).firstDay > today)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

extension ReportPeriod {
    var title: String {
        switch self {
        case .month(let month): month.title
        case .year(let year): year.formatted(.number.grouping(.never))
        }
    }

    var lastMonth: YearMonth {
        lastDay.yearMonth
    }
}

#Preview {
    ReportsView()
        .previewStore()
}
