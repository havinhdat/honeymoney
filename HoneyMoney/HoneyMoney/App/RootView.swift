import SwiftUI

struct RootView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var screen = AppScreen.entry

    var body: some View {
        Group {
            switch store.phase {
            case .loading: ProgressView()
            case .ready: tabs.answersInvitations(store).offersRecovery(store)
            case .failed(let error): LoadFailedView(error: error)
            }
        }
        .task {
            if store.phase == .loading { await store.load() }
            await store.backUpIfDue()
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map({ _ in () }) {
                await store.refreshDay()
                await store.backUpIfDue()
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSSystemTimeZoneDidChange).map({ _ in () }) {
                await store.refreshDay()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task {
                await store.refreshDay()
                await store.backUpIfDue()
                await store.sync?.syncNow()
            }
        }
        .showsSaveErrors(inSheet: false)
    }

    private var tabs: some View {
        TabView(selection: $screen) {
            ForEach(AppScreen.allCases) { item in
                Tab(value: item) {
                    content(of: item)
                } label: {
                    Label { Text(item.title) } icon: { Image(systemName: item.symbol) }
                }
                .badge(item == .settings && hasProblem ? Text(verbatim: "!") : nil)
            }
        }
    }

    private var hasProblem: Bool {
        store.sync?.summary.problem != nil || store.backup?.problem != nil
    }

    @ViewBuilder private func content(of item: AppScreen) -> some View {
        switch item {
        case .entry: EntryView(screen: $screen)
        case .expenses: ExpensesView()
        case .reports: ReportsView()
        case .settings: SettingsView()
        }
    }
}

#Preview {
    RootView()
        .environment(LedgerStore.preview)
}
