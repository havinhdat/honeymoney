import Foundation

nonisolated struct Person: Identifiable, Codable, Hashable, Sendable {
    private static let placeholderNames: Set<String> = ["Person 1", "Person 2", "Me", "Partner"]

    let id: String
    var name: String

    static let first = Person(id: "person-1", name: "Person 1")
    static let second = Person(id: "person-2", name: "Person 2")

    var realName: String? {
        Self.placeholderNames.contains(name) ? nil : name
    }
}
