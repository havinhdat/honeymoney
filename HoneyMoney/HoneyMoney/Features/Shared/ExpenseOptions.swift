import SwiftUI

struct CurrencyPicker: View {
    @Binding var currency: String

    var body: some View {
        Picker("Currency", selection: $currency) {
            Section {
                ForEach(CurrencyList.common, id: \.self) { Text(CurrencyList.title($0)).tag($0) }
            }
            Section {
                ForEach(CurrencyList.more, id: \.self) { Text(CurrencyList.title($0)).tag($0) }
            }
        }
    }
}

struct PersonPicker: View {
    @Environment(LedgerStore.self) private var store
    let title: LocalizedStringKey
    @Binding var personId: String?
    var emptyTitle: LocalizedStringKey?

    var body: some View {
        Picker(title, selection: $personId) {
            if let emptyTitle {
                Text(emptyTitle).tag(String?.none)
            }
            ForEach(store.people) { Text($0.name).tag(String?.some($0.id)) }
        }
    }
}

struct RateButton: View {
    @Binding var draft: ExpenseDraft
    let isLoading: Bool

    @Environment(\.locale) private var locale
    @State private var isEditing = false
    @State private var rateText = ""

    var body: some View {
        Button {
            rateText = draft.rate.map { $0.rate.formatted(.number.grouping(.never).precision(.fractionLength(0...8)).locale(locale)) } ?? ""
            isEditing = true
        } label: {
            if let rate = draft.rate, !draft.needsRate {
                Text("1 \(draft.currency) = \(rate.rate.formatted()) ₫ · \(rate.day.date.formatted(.dateTime.day().month(.abbreviated)))")
            } else if isLoading {
                Text("Getting the rate…")
            } else {
                Label("Type the rate", systemImage: "exclamationmark.circle")
            }
        }
        .font(.footnote)
        .alert("Rate for 1 \(draft.currency)", isPresented: $isEditing) {
            TextField("VND", text: $rateText)
                .keyboardType(.decimalPad)
            Button("Cancel", role: .cancel) {}
            Button("Use rate") {
                guard let value = Money.parse(rateText), value > 0 else { return }
                draft.rate = ExchangeRate(currency: draft.currency, rate: value, day: draft.day)
                draft.hasTypedRate = true
            }
        } message: {
            Text("How many VND is 1 \(draft.currency)? For example, use the rate from your card.")
        }
    }
}

struct RateLoader: ViewModifier {
    private struct Request: Equatable {
        let currency: String
        let day: Day
        let hasTypedRate: Bool
    }

    @Environment(LedgerStore.self) private var store
    @Binding var draft: ExpenseDraft
    @Binding var isLoading: Bool

    func body(content: Content) -> some View {
        content.task(id: Request(currency: draft.currency, day: draft.day, hasTypedRate: draft.hasTypedRate)) {
            guard draft.isForeign, !draft.hasCurrentRate else { return }
            isLoading = true
            let currency = draft.currency
            let day = draft.day
            let rate = try? await store.rates.rate(for: currency, on: day)
            guard !Task.isCancelled else { return }
            isLoading = false
            guard draft.currency == currency, draft.day == day, !draft.hasTypedRate else { return }
            draft.rate = rate
            draft.rateRequestDay = day
        }
    }
}

extension View {
    func loadsRate(for draft: Binding<ExpenseDraft>, isLoading: Binding<Bool>) -> some View {
        modifier(RateLoader(draft: draft, isLoading: isLoading))
    }
}
