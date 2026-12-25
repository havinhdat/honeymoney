import Foundation

nonisolated enum BuildInfo {
    private struct Profile: Decodable {
        let ExpirationDate: Date
    }

    static var lastDay: Date? {
        Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap(expirationDate)
    }

    static func expirationDate(in data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex)
        else { return nil }
        let plist = data[start.lowerBound..<end.upperBound]
        return try? PropertyListDecoder().decode(Profile.self, from: Data(plist)).ExpirationDate
    }
}
