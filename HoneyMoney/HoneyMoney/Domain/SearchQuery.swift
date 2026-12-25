import Foundation

nonisolated struct SearchQuery: Sendable {
    private let text: String

    init(_ text: String) {
        self.text = Self.simplified(text.trimmingCharacters(in: .whitespaces))
    }

    var isEmpty: Bool { text.isEmpty }

    func matches(_ value: String) -> Bool {
        Self.simplified(value).contains(text)
    }

    private static func simplified(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
    }
}
