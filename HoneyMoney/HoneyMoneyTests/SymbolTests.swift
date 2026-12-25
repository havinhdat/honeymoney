import Testing
import UIKit
@testable import HoneyMoney

struct SymbolTests {
    @Test(arguments: Set(CategoryDefaults.all.map(\.symbol) + CategoryEditView.symbols))
    func symbolExists(name: String) {
        #expect(UIImage(systemName: name) != nil)
    }

    @Test func defaultCategoriesHaveUniqueIds() {
        #expect(Set(CategoryDefaults.all.map(\.id)).count == CategoryDefaults.all.count)
        #expect(CategoryDefaults.all.contains { $0.id == CategoryDefaults.othersId })
    }
}
