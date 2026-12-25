import SwiftUI

struct ExpensesView: View {
    private enum Mode: Hashable {
        case list, calendar
    }

    @State private var mode = Mode.list

    var body: some View {
        NavigationStack {
            Group {
                switch mode {
                case .list: ExpenseListView()
                case .calendar: ExpenseCalendarView()
                }
            }
            .navigationTitle("Expenses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $mode) {
                        Text("List").tag(Mode.list)
                        Text("Calendar").tag(Mode.calendar)
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
            }
        }
    }
}

#Preview {
    ExpensesView()
        .previewStore()
}
