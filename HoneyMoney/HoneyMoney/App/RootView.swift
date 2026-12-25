import SwiftUI

struct RootView: View {
    private enum Screen {
        case entry, expenses, reports, settings
    }

    @Environment(LedgerStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var screen = Screen.entry

    var body: some View {
        Group {
            switch store.phase {
            case .loading: ProgressView()
            case .ready: tabs
            case .failed(let error): LoadFailedView(error: error)
            }
        }
        .task {
            if store.phase == .loading { await store.load() }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in () }) {
                await store.refreshDay()
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSSystemTimeZoneDidChange).map({ _ in () }) {
                await store.refreshDay()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await store.refreshDay() }
        }
        .showsSaveErrors(inSheet: false)
    }

    private var tabs: some View {
        TabView(selection: $screen) {
            Tab("Add", systemImage: "plus.circle", value: Screen.entry) { EntryView() }
            Tab("Expenses", systemImage: "list.bullet", value: Screen.expenses) { ExpensesView() }
            Tab("Reports", systemImage: "chart.pie", value: Screen.reports) { ReportsView() }
            Tab("Settings", systemImage: "gearshape", value: Screen.settings) { SettingsView() }
        }
    }
}

#Preview {
    RootView()
        .environment(LedgerStore.preview)
}
