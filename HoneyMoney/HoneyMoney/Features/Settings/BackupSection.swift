import SwiftUI

struct BackupSection: View {
    @Environment(LedgerStore.self) private var store
    @Bindable var backup: AutomaticBackup

    var body: some View {
        Section("iCloud Drive") {
            Toggle("Automatic backup", isOn: $backup.isOn)
                .onChange(of: backup.isOn) {
                    Task { await store.backUpIfDue() }
                }
            if backup.isOn {
                if let problem = backup.problem {
                    Label(problem.text, systemImage: "exclamationmark.icloud")
                        .accessibilityIdentifier("backup-problem")
                }
                LabeledContent("Last backup", value: lastDay)
                    .accessibilityIdentifier("last-backup")
                if backup.problem == nil, backup.status.upload == .waiting {
                    Label("Waiting for iCloud", systemImage: "icloud.and.arrow.up")
                }
                Button("Back up now", systemImage: "arrow.clockwise.icloud") {
                    Task { await store.backUpNow() }
                }
                .disabled(backup.isWorking || !store.canBackUp)
            }
        }
        .task(id: backup.status.upload) {
            while backup.status.upload == .waiting, !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(2))
                } catch {
                    return
                }
                await backup.refresh()
            }
        }
    }

    private var lastDay: String {
        backup.status.lastDay?.date(in: .localGregorian).formatted(date: .abbreviated, time: .omitted) ?? String(localized: "None")
    }
}

extension AutomaticBackup.Problem {
    var text: LocalizedStringKey {
        switch self {
        case .noDrive: "No automatic backup. In the Settings app, open your name, then iCloud, and turn on iCloud Drive for Honey Money."
        case .storageFull: "The iCloud storage is full. The last backup is only on this iPhone until there is space."
        case .notSaved: "The last backup failed. Make sure that your iPhone has free space, then back up again."
        }
    }
}

#Preview {
    NavigationStack { DataView() }
        .previewStore()
}
