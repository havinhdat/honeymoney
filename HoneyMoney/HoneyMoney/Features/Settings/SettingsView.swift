import SwiftUI

struct SettingsView: View {
    @Environment(LedgerStore.self) private var store

    private static let limits = [5, 10, 15, 20, 30, 50].map { $0 * 1_000_000 }

    private var majorLimit: Binding<Int> {
        Binding(
            get: { store.ledger.majorLimit },
            set: { limit in Task { await store.setMajorLimit(limit) } }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink("Fixed costs") { FixedCostsView() }
                    NavigationLink("Categories") { CategoriesView() }
                    NavigationLink("People") { PeopleView() }
                }
                if let sync = store.sync {
                    Section {
                        NavigationLink {
                            SharingView(sync: sync)
                        } label: {
                            Label("Sharing", systemImage: sync.summary.problem == nil ? "person.2.badge.gearshape" : "exclamationmark.icloud")
                        }
                    }
                }
                Section {
                    Picker("Major expense from", selection: majorLimit) {
                        ForEach(limits, id: \.self) { Text($0.vndText).tag($0) }
                    }
                }
                Section {
                    NavigationLink {
                        DataView()
                    } label: {
                        if store.backup?.problem == nil {
                            Text("Import and export")
                        } else {
                            Label("Import and export", systemImage: "exclamationmark.icloud")
                        }
                    }
                    NavigationLink("Recently deleted") { RecentlyDeletedView() }
                } footer: {
                    if hasAutomaticBackup {
                        EmptyView()
                    } else if store.sync?.isOn ?? false {
                        Text("A delete goes to both iPhones. Export a backup regularly.")
                    } else {
                        Text("Your data is only on this iPhone. Export a backup regularly.")
                    }
                }
                Section {
                    LabeledContent("Version", value: version)
                    if let lastDay = BuildInfo.lastDay {
                        LabeledContent("Works until", value: lastDay.formatted(date: .abbreviated, time: .omitted))
                    }
                } footer: {
                    if BuildInfo.lastDay != nil {
                        Text("After this date the app does not open. Install a new build from Xcode before then. Your data stays if you do not delete the app.")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var hasAutomaticBackup: Bool {
        guard let backup = store.backup else { return false }
        return backup.isOn && backup.problem == nil
    }

    private var limits: [Int] {
        Set(Self.limits + [store.ledger.majorLimit]).sorted()
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? ""
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
        .previewStore()
}
