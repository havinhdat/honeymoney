import SwiftUI

struct DayPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var day: Day
    let today: Day

    var body: some View {
        NavigationStack {
            DatePicker("Date", selection: $day.date, in: ...today.date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .padding(.horizontal)
                .frame(maxHeight: .infinity, alignment: .top)
                .navigationTitle("Date")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark", role: .close) { dismiss() }
                    }
                }
        }
        .presentationDetents([.height(460), .large])
        .onChange(of: day) { dismiss() }
    }
}

#Preview {
    @Previewable @State var day = Day(Date(), calendar: .localGregorian)
    DayPickerSheet(day: $day, today: Day(Date(), calendar: .localGregorian))
}
