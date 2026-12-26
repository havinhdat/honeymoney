import CloudKit
import SwiftUI

struct SharingView: View {
    @Environment(LedgerStore.self) private var store
    let sync: HouseholdSync
    @State private var isConfirmingStop = false
    @State private var isConfirmingReset = false

    var body: some View {
        Form {
            if sync.isOn {
                SyncStatusSection(sync: sync)
                actions
            } else {
                start
            }
            #if DEBUG
            SimulatedCloudSection(sync: sync)
            #endif
        }
        .disabled(sync.isWorking)
        .navigationTitle("Sharing")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: isShowingInvitation) {
            if case .cloudKit(let share, let container) = sync.invitation {
                CloudSharingSheet(share: share, container: container) { sync.failure = .notReachable }
                    .ignoresSafeArea()
            }
        }
        .confirmationDialog(stopTitle, isPresented: $isConfirmingStop, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) {
                Task { await sync.stop() }
            }
        } message: {
            if sync.summary.role == .owner {
                Text("\(partnerName) keeps a copy of the expenses, but gets no new changes. To share again, send a new invitation. This also applies if you stop from an old iPhone.")
            } else {
                Text("The expenses stay on this iPhone. New changes do not reach the other iPhone.")
            }
        }
        .confirmationDialog("Reset this iPhone to the shared data?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) {
                Task { await sync.resetToShared() }
            }
        } message: {
            if sync.summary.pendingCount > 0 {
                Text("^[\(sync.summary.pendingCount) change](inflect: true) on this iPhone did not reach iCloud and will be lost.")
            } else {
                Text("This iPhone downloads all shared expenses again.")
            }
        }
        .showsSyncFailures(sync)
    }

    @ViewBuilder private var start: some View {
        if let problem = sync.summary.problem {
            Section {
                Label(problem.text, systemImage: "exclamationmark.icloud")
            }
        }
        Section {
            if store.needsNames {
                NavigationLink {
                    PeopleView()
                } label: {
                    Label("Add your names", systemImage: "person.2")
                }
            } else {
                inviteButton
            }
            Button("Use shared data from iCloud", systemImage: "icloud.and.arrow.down") {
                Task { await sync.findSharedData(store) }
            }
        }
    }

    private var actions: some View {
        Section {
            Button("Sync now", systemImage: "arrow.trianglehead.2.clockwise") {
                Task { await sync.syncNow() }
            }
            if sync.summary.role == .owner {
                inviteButton
            }
            Button("Reset to shared data", systemImage: "arrow.counterclockwise.icloud", role: .destructive) { isConfirmingReset = true }
            Button("Stop sharing", systemImage: "xmark.icloud", role: .destructive) { isConfirmingStop = true }
        }
    }

    private var inviteButton: some View {
        Button("Invite \(partnerName)", systemImage: "person.badge.plus") {
            Task { await sync.invite(store) }
        }
    }

    private var stopTitle: LocalizedStringKey {
        sync.summary.role == .owner ? "Stop sharing with \(partnerName)?" : "Stop sharing on this iPhone?"
    }

    private var partnerName: String {
        store.people.first { $0.id != store.ownerId }?.name ?? ""
    }

    private var isShowingInvitation: Binding<Bool> {
        Binding(
            get: { if case .cloudKit = sync.invitation { true } else { false } },
            set: { if !$0 { sync.invitation = nil } }
        )
    }
}

private struct SyncStatusSection: View {
    let sync: HouseholdSync

    var body: some View {
        Section {
            if let problem = sync.summary.problem {
                Label(problem.text, systemImage: "exclamationmark.icloud")
            } else if !sync.summary.hasAllData {
                HStack {
                    ProgressView()
                    Text("Receiving the shared expenses")
                }
            } else if sync.summary.pendingCount > 0 {
                Label("^[\(sync.summary.pendingCount) change](inflect: true) to send", systemImage: "icloud.and.arrow.up")
                    .accessibilityIdentifier("sync-pending")
            } else {
                Label("Up to date", systemImage: "checkmark.icloud")
                    .accessibilityIdentifier("sync-done")
            }
            if let lastSync = sync.summary.lastSync {
                LabeledContent("Last sync", value: lastSync.formatted(date: .abbreviated, time: .shortened))
            }
        }
    }
}

#if DEBUG
private struct SimulatedCloudSection: View {
    let sync: HouseholdSync
    @State private var isOffline = false

    var body: some View {
        if let cloud = sync.cloud as? SimulatedCloud {
            Section("Simulated iCloud") {
                Toggle("No network", isOn: $isOffline)
                    .onChange(of: isOffline) { _, value in
                        Task { await cloud.setOffline(value) }
                    }
                    .task { isOffline = await cloud.isOffline }
                if case .simulated = sync.invitation {
                    LabeledContent("Invitation", value: "Open")
                }
                if !sync.isOn {
                    Button("Open the invitation") { InvitationInbox.shared.request = .simulated }
                }
            }
        }
    }
}
#endif

private struct CloudSharingSheet: UIViewControllerRepresentable {
    let share: CKShare
    let container: CKContainer
    let onFailure: () -> Void

    func makeUIViewController(context: Context) -> UICloudSharingController {
        let controller = UICloudSharingController(share: share, container: container)
        controller.availablePermissions = [.allowPrivate, .allowReadWrite]
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UICloudSharingController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onFailure: onFailure)
    }

    final class Coordinator: NSObject, UICloudSharingControllerDelegate {
        private let onFailure: () -> Void

        init(onFailure: @escaping () -> Void) {
            self.onFailure = onFailure
        }

        func cloudSharingController(_ controller: UICloudSharingController, failedToSaveShareWithError error: any Error) {
            onFailure()
        }

        func itemTitle(for controller: UICloudSharingController) -> String? {
            "Honey Money"
        }
    }
}

extension SyncProblem {
    var text: LocalizedStringKey {
        switch self {
        case .noAccount: "Sign in to iCloud in the Settings app. Until then, your changes stay on this iPhone."
        case .accountChanged: "The iCloud account changed, so sharing stopped. Your expenses are still on this iPhone."
        case .storageFull: "The iCloud storage is full. New changes stay on this iPhone until there is space."
        case .sharingEnded: "Sharing ended. Your expenses are still on this iPhone."
        case .needsUpdate: "The other iPhone has a newer version of Honey Money. Update the app."
        case .stopped: "Sharing stopped, because the shared data is not available. Your expenses are still on this iPhone."
        }
    }
}
