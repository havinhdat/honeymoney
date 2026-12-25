import SwiftUI

struct ReportsView: View {
    private enum Mode: Hashable {
        case overview, trend
    }

    @Environment(LedgerStore.self) private var store
    @State private var mode = Mode.overview
    @State private var scope = ReportScope.everyday
    @State private var personId: String?
    @State private var chosenPeriod: ReportPeriod?
    @State private var chosenTrend: TrendWindow?
    @State private var trendCategoryIds: Set<String> = []

    private var period: ReportPeriod {
        chosenPeriod ?? .month(store.today.yearMonth)
    }

    private var trend: Binding<TrendWindow> {
        Binding(get: { chosenTrend ?? TrendWindow(today: store.today) }, set: { chosenTrend = $0 })
    }

    var body: some View {
        let report = ReportCalculator(expenses: store.expenses, scope: scope, personId: personId)
        NavigationStack {
            List {
                switch mode {
                case .overview:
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
                    PeopleSection(report: report, period: period)
                case .trend:
                    Section {
                        ScopePicker(scope: $scope)
                            .pickerStyle(.segmented)
                    }
                    TrendSection(report: report, window: trend, categoryIds: $trendCategoryIds)
                }
            }
            .id(mode)
            .navigationTitle("Reports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $mode) {
                        Text("Overview").tag(Mode.overview)
                        Text("Trend").tag(Mode.trend)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ReportFilterMenu(scope: $scope, personId: $personId, showsScope: false)
                }
            }
        }
    }

    private var periodSwipe: some Gesture {
        horizontalSwipe { steps in
            let next = period.moved(by: steps)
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

#Preview {
    ReportsView()
        .previewStore()
}
