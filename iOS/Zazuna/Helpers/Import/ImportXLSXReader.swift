//
//  ImportXLSXReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportXLSXReader: Sendable {
    var maxRows = 200_000
    var maxColumns = 200
    
    private static let builtInDateFormats: Set<Int> = Set(14...22).union(27...36).union(45...47).union(50...58)
    private static let excelDisplayFormat = "%.15g"
    
    func tables(from data: Data) throws(ImportFileError) -> [ImportTable] {
        let zip = try ImportZipReader(data: data)
        let workbook = try parse(zip.contents(of: "xl/workbook.xml"), with: WorkbookParser())
        let relations = try parse(zip.contents(of: "xl/_rels/workbook.xml.rels"), with: RelationsParser())
        let strings: [String] = try zip.entries["xl/sharedStrings.xml"] == nil ? [] : parse(zip.contents(of: "xl/sharedStrings.xml"), with: SharedStringsParser()).strings
        let styles: StylesParser = try zip.entries["xl/styles.xml"] == nil ? StylesParser() : parse(zip.contents(of: "xl/styles.xml"), with: StylesParser())
        let dateStyles = dateStyleIndexes(styles)
        
        var tables: [ImportTable] = []
        var total = 0
        for sheet in workbook.sheets {
            guard let target = relations.targets[sheet.relation] else { continue }
            let path = target.hasPrefix("/") ? String(target.dropFirst()) : "xl/" + target
            guard zip.entries[path] != nil else { continue }
            let parser = SheetParser(strings: strings, dateStyles: dateStyles, is1904: workbook.is1904, maxColumns: maxColumns)
            let rows = try parse(zip.contents(of: path), with: parser).rows
            total += rows.count
            guard total <= maxRows else { throw .tooLarge }
            if !rows.isEmpty {
                tables.append(ImportTable(name: sheet.name, rows: rows))
            }
        }
        guard !tables.isEmpty else { throw .empty }
        return tables
    }
    
    static func isDateFormat(_ code: String) -> Bool {
        var cleaned = ""
        var inQuotes = false
        var inBrackets = false
        for character in code {
            switch character {
            case "\"": inQuotes.toggle()
            case "[" where !inQuotes: inBrackets = true
            case "]" where !inQuotes: inBrackets = false
            default:
                if !inQuotes, !inBrackets {
                    cleaned.append(character)
                }
            }
        }
        let lower = cleaned.lowercased()
        return lower.contains("y") || lower.contains("d")
    }
    
    static func text(fromSerial value: Double, is1904: Bool) -> String? {
        guard value.isFinite, value >= 1, value < 2_958_466 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let base = is1904 ? DateComponents(year: 1904, month: 1, day: 1) : DateComponents(year: 1899, month: 12, day: 30)
        guard let start = calendar.date(from: base) else { return nil }
        let days = value.rounded(.down)
        let minutes = Int(((value - days) * 1_440).rounded())
        guard let day = calendar.date(byAdding: .day, value: Int(days), to: start),
              let moment = calendar.date(byAdding: .minute, value: minutes, to: day) else { return nil }
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: moment)
        let date = String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
        guard minutes > 0 else { return date }
        return date + String(format: " %02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
    }
    
    static func number(_ raw: String) -> String {
        guard let value = Double(raw), value.isFinite else { return raw }
        return String(format: excelDisplayFormat, value)
    }
    
    static func columnIndex(of reference: String) -> Int? {
        var index = 0
        var hasLetters = false
        for scalar in reference.unicodeScalars {
            guard (65...90).contains(scalar.value) || (97...122).contains(scalar.value) else { break }
            hasLetters = true
            index = index * 26 + Int((scalar.value & 0xDF) - 64)
        }
        return hasLetters ? index - 1 : nil
    }
    
    private func parse<Delegate: XMLParserDelegate & Finishing>(_ data: Data, with delegate: Delegate) throws(ImportFileError) -> Delegate {
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldProcessNamespaces = false
        guard parser.parse(), !delegate.failed else { throw .unreadable }
        return delegate
    }
    
    private func dateStyleIndexes(_ styles: StylesParser) -> Set<Int> {
        var result: Set<Int> = []
        for (index, format) in styles.cellFormats.enumerated() {
            if Self.builtInDateFormats.contains(format) || styles.customFormats[format].map({ Self.isDateFormat($0) }) == true {
                result.insert(index)
            }
        }
        return result
    }
}

// MARK: - Parsers

private protocol Finishing: AnyObject {
    var failed: Bool { get }
}

private final class WorkbookParser: NSObject, XMLParserDelegate, Finishing {
    struct Sheet {
        let name: String
        let relation: String
    }
    
    var sheets: [Sheet] = []
    var is1904 = false
    var failed = false
    
    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch local(element) {
        case "sheet":
            let relation = attributes["r:id"] ?? attributes.first { $0.key.hasSuffix(":id") }?.value ?? ""
            sheets.append(Sheet(name: attributes["name"] ?? "", relation: relation))
        case "workbookPr":
            is1904 = attributes["date1904"] == "1" || attributes["date1904"] == "true"
        default:
            break
        }
    }
    
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
        failed = true
    }
}

private final class RelationsParser: NSObject, XMLParserDelegate, Finishing {
    var targets: [String: String] = [:]
    var failed = false
    
    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        guard local(element) == "Relationship", let id = attributes["Id"], let target = attributes["Target"] else { return }
        targets[id] = target
    }
    
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
        failed = true
    }
}

private final class SharedStringsParser: NSObject, XMLParserDelegate, Finishing {
    var strings: [String] = []
    var failed = false
    
    private var current = ""
    private var isText = false
    private var phoneticDepth = 0
    
    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch local(element) {
        case "si": current = ""
        case "rPh": phoneticDepth += 1
        case "t": isText = phoneticDepth == 0
        default: break
        }
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isText {
            current += string
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        switch local(element) {
        case "si": strings.append(current)
        case "rPh": phoneticDepth = max(0, phoneticDepth - 1)
        case "t": isText = false
        default: break
        }
    }
    
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
        failed = true
    }
}

private final class StylesParser: NSObject, XMLParserDelegate, Finishing {
    var customFormats: [Int: String] = [:]
    var cellFormats: [Int] = []
    var failed = false
    
    private var inCellFormats = false
    
    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch local(element) {
        case "numFmt":
            if let id = attributes["numFmtId"].flatMap({ Int($0) }), let code = attributes["formatCode"] {
                customFormats[id] = code
            }
        case "cellXfs":
            inCellFormats = true
        case "xf" where inCellFormats:
            cellFormats.append(attributes["numFmtId"].flatMap { Int($0) } ?? 0)
        default:
            break
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        if local(element) == "cellXfs" {
            inCellFormats = false
        }
    }
    
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
        failed = true
    }
}

private final class SheetParser: NSObject, XMLParserDelegate, Finishing {
    var rows: [[String]] = []
    var failed = false
    
    private var row: [String] = []
    private var column = 0
    private var type = ""
    private var style = 0
    private var value = ""
    private var isValue = false
    private var isInline = false
    
    private let strings: [String]
    private let dateStyles: Set<Int>
    private let is1904: Bool
    private let maxColumns: Int
    
    init(strings: [String], dateStyles: Set<Int>, is1904: Bool, maxColumns: Int) {
        self.strings = strings
        self.dateStyles = dateStyles
        self.is1904 = is1904
        self.maxColumns = maxColumns
    }
    
    func parser(_ parser: XMLParser, didStartElement element: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        switch local(element) {
        case "row":
            row = []
            column = 0
        case "c":
            column = attributes["r"].flatMap { ImportXLSXReader.columnIndex(of: $0) } ?? column
            type = attributes["t"] ?? "n"
            style = attributes["s"].flatMap { Int($0) } ?? 0
            value = ""
        case "v":
            isValue = true
        case "is":
            isInline = true
        case "t" where isInline:
            isValue = true
        default:
            break
        }
    }
    
    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if isValue {
            value += string
        }
    }
    
    func parser(_ parser: XMLParser, didEndElement element: String, namespaceURI: String?, qualifiedName: String?) {
        switch local(element) {
        case "v", "t":
            isValue = false
        case "is":
            isInline = false
        case "c":
            if column < maxColumns {
                if row.count < column {
                    row.append(contentsOf: Array(repeating: "", count: column - row.count))
                }
                let text = cellText().trimmingCharacters(in: .whitespacesAndNewlines)
                if row.count == column {
                    row.append(text)
                } else if column < row.count {
                    row[column] = text
                }
            }
            column += 1
        case "row":
            if row.contains(where: { !$0.isEmpty }) {
                rows.append(row)
            }
        default:
            break
        }
    }
    
    func parser(_ parser: XMLParser, parseErrorOccurred parseError: any Error) {
        failed = true
    }
    
    private func cellText() -> String {
        switch type {
        case "s":
            guard let index = Int(value), strings.indices.contains(index) else { return "" }
            return strings[index]
        case "b":
            return value == "1" ? "TRUE" : "FALSE"
        case "e":
            return ""
        case "n":
            if dateStyles.contains(style), let serial = Double(value), let date = ImportXLSXReader.text(fromSerial: serial, is1904: is1904) {
                return date
            }
            return ImportXLSXReader.number(value)
        default:
            return value
        }
    }
}

private func local(_ name: String) -> String {
    name.split(separator: ":").last.map { String($0) } ?? name
}
