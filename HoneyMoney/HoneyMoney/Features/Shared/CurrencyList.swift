import Foundation

enum CurrencyList {
    static let common = ["VND", "JPY", "USD", "THB", "KRW", "SGD", "EUR"]
    static let more = ["AUD", "CAD", "CHF", "CNY", "GBP", "HKD", "IDR", "INR", "KHR", "LAK", "MYR", "NZD", "PHP", "TWD"]

    static func title(_ code: String) -> String {
        guard let name = Locale.current.localizedString(forCurrencyCode: code) else { return code }
        return "\(code) – \(name)"
    }
}
