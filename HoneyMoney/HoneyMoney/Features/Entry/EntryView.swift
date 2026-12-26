import SwiftUI

struct EntryView: View {
    @Environment(LedgerStore.self) private var store
    @Binding var screen: AppScreen
    @State private var model: EntryModel?

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    EntryForm(model: model, screen: $screen)
                }
            }
            .navigationTitle("New expense")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            guard model == nil else { return }
            let created = EntryModel(day: store.today, currency: store.currency, paidBy: store.ownerId)
            created.rankCategories(in: store)
            model = created
        }
    }
}

private enum EntryField {
    case amount
    case memo
}

private struct EntryForm: View {
    @Environment(LedgerStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Bindable var model: EntryModel
    @Binding var screen: AppScreen
    @FocusState private var focus: EntryField?
    @State private var isKeyboardVisible = false
    @State private var isShowingBills = false
    @State private var isShowingPeople = false

    var body: some View {
        VStack(spacing: 12) {
            AmountHeader(model: model, focus: $focus)
            MemoField(memo: $model.draft.memo, focus: $focus)
            EntryOptionsBar(model: model)
            ScrollView {
                if store.needsNames {
                    namesButton
                }
                if !store.waitingBills.isEmpty {
                    billsButton
                }
                CategoryGrid(categories: model.rankedCategories, likelyIds: model.likelyCategoryIds) { category in
                    Task { await model.save(categoryId: category.id, in: store) }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .contentMargins(.bottom, 64, for: .scrollContent)
        }
        .background { Color(.systemGroupedBackground).ignoresSafeArea() }
        .loadsRate(for: $model.draft, isLoading: $model.isLoadingRate)
        .overlay(alignment: .bottom) {
            if focus != nil, isKeyboardVisible {
                KeyboardNavigationBar(screen: $screen) { focus = nil }
            }
        }
        .onGeometryChange(for: Bool.self) { $0.safeAreaInsets.bottom > KeyboardNavigationBar.smallestKeyboardHeight } action: {
            isKeyboardVisible = $0
        }
        .sensoryFeedback(.success, trigger: model.savedCount)
        .sensoryFeedback(.error, trigger: model.rejectedCount)
        .onAppear { focus = .amount }
        .onChange(of: model.savedCount) { focus = .amount }
        .onChange(of: model.draft.amountText) {
            model.removeSavedText()
            model.clearNotice()
            model.refreshLikelyCategories(in: store)
        }
        .onChange(of: model.draft.rate) { model.clearRateNotice() }
        .onChange(of: store.expenses) { model.clearOldNotice(in: store) }
        .onChange(of: model.draft.currency) { _, currency in
            store.currency = currency
            focus = .amount
        }
        .onChange(of: store.ledger.categories) { model.rankCategories(in: store) }
        .onChange(of: store.ownerId) { _, ownerId in model.startAgain(today: store.today, ownerId: ownerId) }
        .onChange(of: scenePhase) { old, _ in
            guard old == .background else { return }
            model.startAgain(today: store.today, ownerId: store.ownerId)
        }
        .onChange(of: store.today) { _, today in
            model.startAgain(today: today, ownerId: store.ownerId)
            model.rankCategories(in: store)
        }
        .sheet(isPresented: $isShowingBills) { WaitingBillsView() }
        .sheet(isPresented: $isShowingPeople) { NamesSheet() }
    }

    private var namesButton: some View {
        Button {
            isShowingPeople = true
        } label: {
            Label("Add your names", systemImage: "person.2")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
    }

    private var billsButton: some View {
        Button {
            isShowingBills = true
        } label: {
            Label("^[\(store.waitingBills.count) bill](inflect: true) waiting for an amount", systemImage: "bell.badge")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .padding(.horizontal)
    }
}

private struct AmountHeader: View {
    @Environment(LedgerStore.self) private var store
    @Bindable var model: EntryModel
    var focus: FocusState<EntryField?>.Binding

    var body: some View {
        VStack(spacing: 4) {
            TextField("0", text: $model.draft.amountText)
                .font(.largeTitle.bold())
                .monospacedDigit()
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .focused(focus, equals: .amount)
                .accessibilityLabel(model.draft.isForeign ? Text("Amount in \(model.draft.currency)") : Text("Amount in thousand VND"))
                .accessibilityIdentifier("amount")
            detail
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(minHeight: 28)
            if model.draft.isForeign {
                RateButton(draft: $model.draft, isLoading: model.isLoadingRate)
            }
        }
        .padding(.horizontal)
        .padding(.top, 8)
    }

    @ViewBuilder private var detail: some View {
        switch model.notice {
        case .saved(let expense):
            HStack {
                Text("\(store.category(expense.categoryId)?.name ?? "") \(expense.amountVND.vndText) saved\(expense.isMajor ? String(localized: ", major") : "")")
                    .lineLimit(1)
                Button("Undo", systemImage: "arrow.uturn.backward") {
                    Task { await model.undo(expense, in: store) }
                }
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.tint)
            }
        case .needsAmount:
            Text("Type an amount first")
                .foregroundStyle(.red)
        case .needsRate:
            Text("This currency needs a rate")
                .foregroundStyle(.red)
        case nil:
            if let amount = model.draft.amountVND, amount > 0 {
                Text("\(amount.vndText)\(model.isMajor(in: store) ? String(localized: ", major") : "")")
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("preview")
            } else if model.draft.amountText.isEmpty {
                Text(model.draft.isForeign ? "Full amount in \(model.draft.currency)" : "In thousands: 10 is \(10_000.vndText)")
            } else if !model.draft.needsRate {
                Text("This amount is not valid")
                    .foregroundStyle(.red)
            }
        }
    }
}

private struct MemoField: View {
    @Binding var memo: String
    var focus: FocusState<EntryField?>.Binding

    var body: some View {
        HStack {
            Image(systemName: "text.bubble")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Memo", text: $memo)
                .autocorrectionDisabled()
                .focused(focus, equals: .memo)
                .submitLabel(.done)
                .onSubmit { focus.wrappedValue = .amount }
                .accessibilityIdentifier("memo")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemGroupedBackground), in: .capsule)
        .contentShape(.capsule)
        .onTapGesture { focus.wrappedValue = .memo }
        .padding(.horizontal)
    }
}

private struct NamesSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PeopleView()
                .showsSaveErrors(inSheet: true)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

#Preview {
    EntryView(screen: .constant(.entry))
        .previewStore()
}
