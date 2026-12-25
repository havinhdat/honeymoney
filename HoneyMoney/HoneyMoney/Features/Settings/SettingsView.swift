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
                Section {
                    Picker("Major from", selection: majorLimit) {
                        ForEach(limits, id: \.self) { Text($0.vndText).tag($0) }
                    }
                } footer: {
                    Text("An expense of this amount or more is major. Everyday reports leave it out. A change applies to new and edited expenses.")
                }
                Section {
                    NavigationLink("Import and export") { DataView() }
                    NavigationLink("Recently deleted") { RecentlyDeletedView() }
                } footer: {
                    Text("Your data is only on this iPhone. It does not sync yet. Export a backup regularly.")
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
