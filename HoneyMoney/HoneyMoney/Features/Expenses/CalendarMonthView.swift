import SwiftUI
import UIKit

struct CalendarMonthView: UIViewRepresentable {
    let totals: [Day: Int]
    let today: Day
    @Binding var month: YearMonth
    @Binding var selectedDay: Day?

    func makeCoordinator() -> Coordinator {
        Coordinator(month: $month, selectedDay: $selectedDay)
    }

    func makeUIView(context: Context) -> UICalendarView {
        let view = UICalendarView()
        view.calendar = .localGregorian
        view.delegate = context.coordinator
        view.availableDateRange = DateInterval(start: .distantPast, end: today.date)
        view.wantsDateDecorations = true
        let selection = UICalendarSelectionSingleDate(delegate: context.coordinator)
        selection.selectedDate = selectedDay?.components
        view.selectionBehavior = selection
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UICalendarView, context: Context) {
        context.coordinator.month = $month
        context.coordinator.selectedDay = $selectedDay
        if view.availableDateRange.end != today.date {
            view.availableDateRange = DateInterval(start: .distantPast, end: today.date)
        }
        guard context.coordinator.totals != totals else { return }
        let changed = Set(context.coordinator.totals.keys).union(totals.keys)
        context.coordinator.totals = totals
        view.reloadDecorations(forDateComponents: changed.map(\.components), animated: false)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UICalendarView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        return uiView.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        )
    }

    final class Coordinator: NSObject, UICalendarViewDelegate, UICalendarSelectionSingleDateDelegate {
        var month: Binding<YearMonth>
        var selectedDay: Binding<Day?>
        var totals: [Day: Int] = [:]

        init(month: Binding<YearMonth>, selectedDay: Binding<Day?>) {
            self.month = month
            self.selectedDay = selectedDay
        }

        func calendarView(_ calendarView: UICalendarView, decorationFor dateComponents: DateComponents) -> UICalendarView.Decoration? {
            guard let day = Day(dateComponents), let total = totals[day], total > 0 else { return nil }
            return .customView {
                let label = UILabel()
                label.text = total.compactVNDText
                label.font = .preferredFont(forTextStyle: .caption2)
                label.adjustsFontSizeToFitWidth = true
                label.minimumScaleFactor = 0.7
                label.textColor = .secondaryLabel
                label.accessibilityLabel = total.vndText
                return label
            }
        }

        func calendarView(_ calendarView: UICalendarView, didChangeVisibleDateComponentsFrom previousDateComponents: DateComponents) {
            let visible = calendarView.visibleDateComponents
            guard let year = visible.year, let number = visible.month else { return }
            let shown = YearMonth(year: year, month: number)
            guard month.wrappedValue != shown else { return }
            month.wrappedValue = shown
        }

        func dateSelection(_ selection: UICalendarSelectionSingleDate, didSelectDate dateComponents: DateComponents?) {
            selectedDay.wrappedValue = dateComponents.flatMap { Day($0) }
        }
    }
}

private extension Day {
    init?(_ components: DateComponents) {
        guard let year = components.year, let month = components.month, let day = components.day else { return nil }
        self.init(year: year, month: month, day: day)
    }

    var components: DateComponents {
        DateComponents(calendar: .localGregorian, year: year, month: month, day: day)
    }
}
