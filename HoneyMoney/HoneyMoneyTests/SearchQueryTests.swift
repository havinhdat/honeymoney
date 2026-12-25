import Foundation
import Testing
@testable import HoneyMoney

struct SearchQueryTests {
    @Test(arguments: ["Tiền điện", "tien dien", "TIEN DIEN", "điện", "dien", "tiền d", " dien "])
    func findsVietnameseWithAndWithoutAccents(query: String) {
        #expect(SearchQuery(query).matches("Tiền điện"))
        #expect(SearchQuery(query).matches("Tiền điện".decomposedStringWithCanonicalMapping))
    }

    @Test func findsCapitalD() {
        #expect(SearchQuery("do xang").matches("Đổ xăng"))
    }

    @Test func rejectsOtherText() {
        #expect(!SearchQuery("nuoc").matches("Tiền điện"))
    }

    @Test func spacesAreAnEmptyQuery() {
        #expect(SearchQuery("  ").isEmpty)
    }
}
