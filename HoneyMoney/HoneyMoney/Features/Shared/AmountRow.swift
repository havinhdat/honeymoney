import SwiftUI

struct AmountRow<Label: View, Amount: View>: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @ViewBuilder let label: Label
    @ViewBuilder let amount: Amount

    var body: some View {
        if textSize.isAccessibilitySize {
            VStack(alignment: .leading) {
                label
                VStack(alignment: .leading) { amount }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack {
                label
                Spacer()
                VStack(alignment: .trailing) { amount }
            }
        }
    }
}

#Preview {
    List {
        AmountRow {
            Text("Lunch")
        } amount: {
            Text(85_000.vndText)
        }
    }
}
