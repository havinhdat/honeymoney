import Foundation
import Testing
@testable import HoneyMoney

struct MoneyTests {
    @Test(arguments: [
        ("10", 10_000), ("82.5", 82_500), ("82,5", 82_500), ("123.45", 123_450),
        ("0.001", 1), ("1200", 1_200_000), ("0", 0), ("5.", 5_000), (".5", 500)
    ])
    func typedNumberIsInThousands(text: String, expected: Int) {
        #expect(Money.vndFromThousands(text) == expected)
    }

    @Test(arguments: ["", ".", "1.2.3", "abc", "-5", "1.2345", "1e5", "9999999999999"])
    func invalidTextGivesNoAmount(text: String) {
        #expect(Money.vndFromThousands(text) == nil)
    }

    @Test func amountTextReadsBackToTheSameAmount() {
        for locale in ["en_US", "vi_VN"].map(Locale.init(identifier:)) {
            for amount in [1, 500, 82_500, 123_450, 1_200_000, 123_456_789] {
                #expect(Money.vndFromThousands(Money.thousandsText(fromVND: amount, locale: locale)) == amount)
            }
        }
    }

    @Test func conversionRoundsHalfUpToWholeDong() throws {
        let half = try #require(Decimal(string: "0.5"))
        #expect(Money.convertToVND(1, rate: half) == 1)
        #expect(Money.convertToVND(3, rate: half) == 2)
        #expect(Money.convertToVND(1500, rate: try #require(Decimal(string: "160.82"))) == 241_230)
        #expect(Money.convertToVND(try #require(Decimal(string: "12.34")), rate: 25_811) == 318_508)
        #expect(Money.convertToVND(0, rate: 100) == 0)
    }

    @Test func conversionRejectsAnInvalidRate() {
        #expect(Money.convertToVND(10, rate: 0) == nil)
        #expect(Money.convertToVND(10, rate: -1) == nil)
    }

    @Test func originalAmountKeepsExactDecimals() throws {
        let original = OriginalAmount(
            amount: try #require(Decimal(string: "12.34")),
            currency: "USD",
            rate: try #require(Decimal(string: "160.82")),
            rateDay: TestData.day("2026-12-25")
        )
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(OriginalAmount.self, from: data) == original)
        #expect(String(decoding: data, as: UTF8.self).contains("\"160.82\""))
    }
}
