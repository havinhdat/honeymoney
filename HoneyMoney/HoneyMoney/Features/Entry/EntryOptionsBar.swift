import SwiftUI

struct EntryOptionsBar: View {
    @Environment(LedgerStore.self) private var store
    @Bindable var model: EntryModel
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var isPickingDay = false

    var body: some View {
        if textSize > .xLarge {
            ScrollView(.horizontal) { buttons }
                .scrollIndicators(.hidden)
        } else {
            buttons
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var buttons: some View {
        HStack(spacing: 5) {
            dayButton.fixedSize()
            personButton
            currencyMenu.fixedSize()
            majorButton.fixedSize()
        }
        .lineLimit(1)
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.regular)
        .padding(.horizontal)
    }

    private var dayButton: some View {
        Button(model.draft.day.title(today: store.today), systemImage: "calendar") {
            isPickingDay = true
        }
        .tint(model.draft.day == store.today ? nil : .orange)
        .popover(isPresented: $isPickingDay) {
            DatePicker("Date", selection: $model.draft.day.date, in: ...store.today.date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .frame(minWidth: 320, minHeight: 340)
                .padding()
                .presentationCompactAdaptation(.popover)
                .onChange(of: model.draft.day) { isPickingDay = false }
        }
    }

    private var personButton: some View {
        Button(store.personName(model.draft.paidBy) ?? String(localized: "Nobody"), systemImage: "person") {
            guard let next = store.people.first(where: { $0.id != model.draft.paidBy }) else { return }
            model.draft.paidBy = next.id
        }
        .tint(model.draft.paidBy == store.ownerId ? nil : .orange)
        .accessibilityHint("Changes who paid")
        .accessibilityIdentifier("person")
    }

    private var currencyMenu: some View {
        Menu(model.draft.currency, systemImage: "banknote") {
            CurrencyPicker(currency: $model.draft.currency)
                .pickerStyle(.inline)
        }
        .tint(model.draft.isForeign ? .orange : nil)
        .accessibilityLabel("Currency \(model.draft.currency)")
    }

    private var majorButton: some View {
        let isMajor = model.isMajor(in: store)
        return Button {
            model.draft.majorChoice = !isMajor
        } label: {
            Image(systemName: isMajor ? "star.fill" : "star")
        }
        .accessibilityLabel("Major")
        .tint(isMajor ? .orange : nil)
        .accessibilityAddTraits(isMajor ? .isSelected : [])
    }
}
