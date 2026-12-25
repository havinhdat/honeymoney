import SwiftUI
import UniformTypeIdentifiers

struct DataView: View {
    @Environment(LedgerStore.self) private var store
    @State private var isPickingFile = false
    @State private var isWorking = false
    @State private var plan: MoneyNoteImport?
    @State private var isPickingBackup = false
    @State private var problem: String?
    @State private var result: String?

    var body: some View {
        Form {
            Section {
                ShareLink("Expenses (CSV)", item: csv(.expenses), preview: SharePreview("Expenses"))
                ShareLink("Categories (CSV)", item: csv(.categories), preview: SharePreview("Categories"))
                ShareLink("Fixed costs (CSV)", item: csv(.fixedCosts), preview: SharePreview("Fixed costs"))
                ShareLink("Full backup (JSON)", item: BackupExport(ledger: store.ledger, day: store.today), preview: SharePreview("Honey Money backup"))
            } header: {
                Text("Export")
            }
            Section {
                ShareLink("Expenses for MoneyNote (CSV)", item: csv(.moneyNote), preview: SharePreview("Expenses for MoneyNote"))
            } footer: {
                Text("Same layout as a MoneyNote export. It leaves out who paid, Major, and the original currency. Use the full backup to keep everything.")
            }
            Section {
                Button("Import from MoneyNote", systemImage: "square.and.arrow.down") {
                    result = nil
                    isPickingFile = true
                }
                Button("Restore a backup", systemImage: "clock.arrow.circlepath") {
                    result = nil
                    isPickingBackup = true
                }
                .restoresBackup(isPicking: $isPickingBackup) {
                    result = String(localized: "Backup restored")
                }
            } header: {
                Text("Import")
            } footer: {
                Text("You can import a newer MoneyNote file again. Expenses that are already here are not added twice.")
            }
            if isWorking {
                ProgressView("Working…")
            }
            if let result {
                Label(result, systemImage: "checkmark.circle")
            }
        }
        .disabled(isWorking)
        .navigationTitle("Import and export")
        .navigationBarTitleDisplayMode(.inline)
        .fileImporter(isPresented: $isPickingFile, allowedContentTypes: [.commaSeparatedText]) { picked in
            Task { await open(picked) }
        }
        .sheet(item: $plan) { plan in
            ImportSummaryView(plan: plan) {
                isWorking = true
                defer { isWorking = false }
                guard await store.apply(plan) else { return }
                result = String(localized: "\(plan.addedExpenses) expenses imported")
            }
        }
        .alert("Could not open the file", isPresented: isShowingProblem, presenting: problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { Text($0) }
    }

    private var isShowingProblem: Binding<Bool> {
        Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })
    }

    private func csv(_ kind: ExportKind) -> CSVExport {
        CSVExport(kind: kind, ledger: store.ledger, day: store.today)
    }

    private func open(_ picked: Result<URL, any Error>) async {
        isWorking = true
        defer { isWorking = false }
        do {
            let data = try await ImportedFile.read(picked.get())
            plan = try await store.planImport(ImportedFile.text(data))
        } catch {
            problem = message(for: error)
        }
    }

    private func message(for error: any Error) -> String {
        switch error {
        case ImportError.notMoneyNote:
            String(localized: "This is not a MoneyNote export. Export a CSV file from MoneyNote and try again.")
        case ImportError.invalidRow(let row):
            String(localized: "Row \(row) has a date or an amount that the app cannot read. Nothing was imported.")
        default:
            String(localized: "The app cannot read this file. Nothing was changed.")
        }
    }
}

extension MoneyNoteImport: Identifiable {
    nonisolated var id: Int {
        changes.count
    }
}

private struct ImportSummaryView: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let plan: MoneyNoteImport
    let apply: () async -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("New expenses", value: plan.addedExpenses.formatted())
                    LabeledContent("Updated", value: plan.changedExpenses.formatted())
                    LabeledContent("Already here", value: plan.knownExpenses.formatted())
                    LabeledContent("No longer in the file", value: plan.removedExpenses.formatted())
                    LabeledContent("New categories", value: plan.addedCategories.formatted())
                    LabeledContent("Skipped rows", value: plan.skippedRows.formatted())
                } footer: {
                    Text("MoneyNote does not save who paid, so imported expenses have no person.")
                }
                if !plan.changedFixedCosts.isEmpty {
                    Section("Changed fixed costs") {
                        ForEach(plan.changedFixedCosts) { Text($0.memo.isEmpty ? String(localized: "Fixed cost") : $0.memo) }
                    }
                }
                if !plan.addedFixedCosts.isEmpty {
                    Section {
                        ForEach(plan.addedFixedCosts) { cost in
                            LabeledContent(cost.memo.isEmpty ? String(localized: "Fixed cost") : cost.memo) {
                                Text(cost.end.map { String(localized: "Ends \($0.date.formatted(date: .abbreviated, time: .omitted))") } ?? String(localized: "No end"))
                            }
                        }
                    } header: {
                        Text("Fixed costs")
                    } footer: {
                        Text("Some of these end with the file. To continue one, open it in Fixed costs and turn off its end.")
                    }
                }
            }
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Import") {
                        dismiss()
                        Task { await apply() }
                    }
                    .disabled(plan.changes.isEmpty)
                }
            }
        }
    }
}

#Preview {
    NavigationStack { DataView() }
        .previewStore()
}
