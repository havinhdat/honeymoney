import SwiftUI

extension Binding where Value == Day {
    var date: Binding<Date> {
        Binding<Date>(
            get: { wrappedValue.date },
            set: { wrappedValue = Day($0, calendar: .localGregorian) }
        )
    }
}
