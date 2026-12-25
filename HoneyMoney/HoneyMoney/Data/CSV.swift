import Foundation

nonisolated enum CSV {
    static func parse(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = String.UnicodeScalarView()
        var isQuoted = false
        var scalars = text.unicodeScalars.makeIterator()
        var pending = scalars.next()
        if pending == "\u{FEFF}" { pending = scalars.next() }

        func finishRow() {
            row.append(String(field))
            field = String.UnicodeScalarView()
            if row != [""] { rows.append(row) }
            row = []
        }

        while let scalar = pending {
            pending = scalars.next()
            if isQuoted {
                if scalar != "\"" {
                    field.append(scalar)
                } else if pending == "\"" {
                    field.append(scalar)
                    pending = scalars.next()
                } else {
                    isQuoted = false
                }
                continue
            }
            switch scalar {
            case "\"" where field.isEmpty:
                isQuoted = true
            case ",":
                row.append(String(field))
                field = String.UnicodeScalarView()
            case "\r":
                if pending == "\n" { pending = scalars.next() }
                finishRow()
            case "\n":
                finishRow()
            default:
                field.append(scalar)
            }
        }
        if !field.isEmpty || !row.isEmpty { finishRow() }
        return rows
    }

    static func write(_ rows: [[String]]) -> String {
        "\u{FEFF}" + lines(rows, ending: "\r\n")
    }

    static func lines(_ rows: [[String]], ending: String) -> String {
        rows.map { $0.map(escaped).joined(separator: ",") + ending }.joined()
    }

    private static func escaped(_ field: String) -> String {
        let needsQuotes = field.unicodeScalars.contains { ["\"", ",", "\n", "\r"].contains($0) }
        return needsQuotes ? "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : field
    }
}
