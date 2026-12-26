import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated struct BackupExport: Transferable, Sendable {
    let ledger: Ledger
    let day: Day

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .json) { try LedgerCoding.encode($0.ledger) }
            .suggestedFileName { "Honey Money backup \($0.day.text).json" }
    }
}
