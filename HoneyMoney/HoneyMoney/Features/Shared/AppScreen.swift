import SwiftUI

enum AppScreen: CaseIterable, Identifiable {
    case entry, expenses, reports, settings

    var id: Self { self }

    var title: LocalizedStringResource {
        switch self {
        case .entry: "Add"
        case .expenses: "Expenses"
        case .reports: "Reports"
        case .settings: "Settings"
        }
    }

    var symbol: String {
        switch self {
        case .entry: "plus.circle"
        case .expenses: "list.bullet"
        case .reports: "chart.pie"
        case .settings: "gearshape"
        }
    }
}
