//
//  ImportPlanner.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportPlanner: Sendable {
    var maxRows = 100
    var maxPages = 8
    var maxChars = 12_000
    var maxImages = 8
    var headerRows = 3
    var excerptRows = 12
    var excerptChars = 3_800
    var maxCell = 200
    var maxProbeImages = 3
    var masker = ImportMasker()
    
    private let lineOverhead = 8
    
    private static let datePattern = try? NSRegularExpression(pattern: "(?<![0-9])(?:[0-9]{1,2}[./-][0-9]{1,2}[./-][0-9]{2,4}|[0-9]{4}-[0-9]{2}-[0-9]{2})(?![0-9])")
    private static let amountPattern = try? NSRegularExpression(pattern: "[0-9][0-9 \u{00A0}\u{202F}',.]*[.,][0-9]{1,2}(?![0-9])")
    
    func parts(of file: ImportFile, index: Int) -> [ImportPart] {
        switch file.content {
        case .tables(let tables): tableParts(tables, file: index)
        case .pdf(let pages, _): pdfParts(pages, file: index)
        case .images(let images): imageParts(count: images.count, file: index)
        case .text(let text): textParts(text, file: index)
        }
    }
    
    func excerpt(of files: [ImportFile]) -> (text: String, images: [(file: Int, image: ImportPart.Image)]) {
        var blocks: [String] = []
        var images: [(file: Int, image: ImportPart.Image)] = []
        
        for (index, file) in files.enumerated() {
            var body = ""
            switch file.content {
            case .tables(let tables):
                let sheets = tables.map { "\(masker.mask($0.name)) (\($0.rows.count) rows)" }.joined(separator: ", ")
                body = "=== File \(index): table, sheets: \(sheets) ===\n"
                for table in tables {
                    body += "Sheet: \(masker.mask(table.name))\n"
                    for (row, cells) in table.rows.prefix(excerptRows).enumerated() {
                        body += ([String(row + 1)] + cells.map { cell($0) }).joined(separator: "\t") + "\n"
                    }
                }
            case .pdf(let pages, _):
                body = "=== File \(index): PDF, \(pages.count) pages ===\n"
                if let page = pages.first(where: { $0.text != nil }), let text = page.text {
                    body += masker.mask(text)
                }
                if pages.first?.text == nil, images.count < maxProbeImages, let first = pages.first {
                    images.append((index, .pdfPage(first.number)))
                    body += "(first page is a scan: image \(images.count - 1))\n"
                }
            case .images(let photos):
                body = "=== File \(index): \(photos.count) screenshots ===\n"
                if images.count < maxProbeImages, !photos.isEmpty {
                    images.append((index, .photo(0)))
                    body += "(first screenshot: image \(images.count - 1))\n"
                }
            case .text(let text):
                body = "=== File \(index): text ===\n" + masker.mask(String(text.prefix(excerptChars)))
            }
            blocks.append(String(body.prefix(excerptChars)))
        }
        return (blocks.joined(separator: "\n"), images)
    }
    
    // MARK: - Parts
    
    private func tableParts(_ tables: [ImportTable], file: Int) -> [ImportPart] {
        var parts: [ImportPart] = []
        var offset = 0
        for table in tables {
            defer { offset += table.rows.count }
            guard table.rows.count >= 2 else { continue }
            let header = Array(table.rows.indices.prefix(headerRows))
            let data = Array(table.rows.indices.dropFirst(headerRows))
            let headerChars = header.reduce(0) { $0 + rowLength(table.rows[$1]) }
            var chunks: [[Int]] = []
            var chunk: [Int] = []
            var chars = headerChars
            for row in data {
                let length = rowLength(table.rows[row])
                if !chunk.isEmpty, chunk.count >= maxRows || chars + length > maxChars {
                    chunks.append(chunk)
                    chunk = []
                    chars = headerChars
                }
                chunk.append(row)
                chars += length
            }
            if !chunk.isEmpty || chunks.isEmpty {
                chunks.append(chunk)
            }
            
            for (index, chunk) in chunks.enumerated() {
                var lines = ["Sheet: \(masker.mask(table.name))"]
                var numbers: Set<Int> = []
                if index > 0 {
                    for row in header {
                        lines.append((["Header"] + table.rows[row].map { cell($0) }).joined(separator: "\t"))
                    }
                }
                for row in (index == 0 ? header : []) + chunk {
                    let number = offset + row + 1
                    numbers.insert(number)
                    lines.append(([String(number)] + table.rows[row].map { cell($0) }).joined(separator: "\t"))
                }
                let expected = chunk.filter { looksLikeMovement(table.rows[$0]) }.count
                let first = offset + (chunk.first ?? header.first ?? 0) + 1
                let last = offset + (chunk.last ?? header.last ?? 0) + 1
                parts.append(ImportPart(
                    id: UUID(), file: file, pages: 1, text: lines.joined(separator: "\n"), images: [], rows: numbers,
                    expected: expected, overlapsPrevious: false, span: first...max(first, last)
                ))
            }
        }
        return parts
    }
    
    private func pdfParts(_ pages: [ImportPDFPage], file: Int) -> [ImportPart] {
        var parts: [ImportPart] = []
        var lineNumber = 0
        var lines: [String] = []
        var numbers: Set<Int> = []
        var pageRange: (first: Int, last: Int)?
        var pageCount = 0
        var chars = 0
        var expected = 0
        var scans: [Int] = []
        
        func flushText() {
            guard let range = pageRange, !lines.isEmpty else { return }
            parts.append(ImportPart(
                id: UUID(), file: file, pages: max(pageCount, 1), text: lines.joined(separator: "\n"), images: [], rows: numbers,
                expected: expected, overlapsPrevious: false, span: range.first...range.last
            ))
            lines = []
            numbers = []
            pageRange = nil
            pageCount = 0
            chars = 0
            expected = 0
        }
        
        func flushScans() {
            for chunk in stride(from: 0, to: scans.count, by: maxImages).map({ Array(scans[$0..<min($0 + maxImages, scans.count)]) }) {
                guard let first = chunk.first, let last = chunk.last else { continue }
                parts.append(ImportPart(
                    id: UUID(), file: file, pages: chunk.count, text: "", images: chunk.map { .pdfPage($0) }, rows: [],
                    expected: 0, overlapsPrevious: false, span: first...last
                ))
            }
            scans = []
        }
        
        for page in pages {
            guard let text = page.text else {
                flushText()
                scans.append(page.number)
                continue
            }
            flushScans()
            
            let pageLines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let pageExpected = pageLines.filter { looksLikeMovement($0) }.count
            let pageChars = pageLines.reduce(0) { $0 + $1.count + lineOverhead }
            if pageCount > 0, pageCount >= maxPages || chars + pageChars > maxChars || expected + pageExpected > maxRows {
                flushText()
            }
            
            lines.append("--- Page \(page.number) ---")
            pageRange = (pageRange?.first ?? page.number, page.number)
            pageCount += 1
            for line in pageLines {
                if chars > maxChars || expected >= maxRows {
                    flushText()
                    lines.append("--- Page \(page.number) ---")
                    pageRange = (page.number, page.number)
                    pageCount = 1
                }
                lineNumber += 1
                numbers.insert(lineNumber)
                let masked = masker.mask(String(line.prefix(maxCell * 2)))
                lines.append("\(lineNumber)\t\(masked)")
                chars += masked.count + lineOverhead
                if looksLikeMovement(line) {
                    expected += 1
                }
            }
        }
        flushText()
        flushScans()
        return parts
    }
    
    private func imageParts(count: Int, file: Int) -> [ImportPart] {
        guard count > 0 else { return [] }
        var parts: [ImportPart] = []
        var start = 0
        while start < count {
            let end = min(start + maxImages, count)
            parts.append(ImportPart(
                id: UUID(), file: file, pages: end - start, text: "", images: (start..<end).map { .photo($0) }, rows: [],
                expected: 0, overlapsPrevious: start > 0, span: (start + 1)...end
            ))
            guard end < count else { break }
            start = end - 1
        }
        return parts
    }
    
    private func textParts(_ text: String, file: Int) -> [ImportPart] {
        let all = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var parts: [ImportPart] = []
        var lines: [String] = []
        var numbers: Set<Int> = []
        var chars = 0
        var expected = 0
        
        func flush() {
            guard let first = numbers.min(), let last = numbers.max() else { return }
            parts.append(ImportPart(
                id: UUID(), file: file, pages: 1, text: lines.joined(separator: "\n"), images: [], rows: numbers,
                expected: expected, overlapsPrevious: false, span: first...last
            ))
            lines = []
            numbers = []
            chars = 0
            expected = 0
        }
        
        for (offset, line) in all.enumerated() {
            if !lines.isEmpty, chars > maxChars || numbers.count >= maxRows {
                flush()
            }
            let number = offset + 1
            let masked = masker.mask(String(line.prefix(maxCell * 2)))
            lines.append("\(number)\t\(masked)")
            numbers.insert(number)
            chars += masked.count + lineOverhead
            if looksLikeMovement(line) {
                expected += 1
            }
        }
        flush()
        return parts
    }
    
    // MARK: - Helpers
    
    private func rowLength(_ row: [String]) -> Int {
        row.reduce(lineOverhead) { $0 + min($1.count, maxCell) + 1 }
    }
    
    private func cell(_ text: String) -> String {
        let flat = text.replacingOccurrences(of: "\t", with: " ").replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " ")
        return masker.mask(String(flat.prefix(maxCell)))
    }
    
    private func looksLikeMovement(_ row: [String]) -> Bool {
        looksLikeMovement(row.joined(separator: "\t"))
    }
    
    private func looksLikeMovement(_ line: String) -> Bool {
        let range = NSRange(line.startIndex..., in: line)
        guard let date = Self.datePattern, date.firstMatch(in: line, range: range) != nil else { return false }
        guard let amount = Self.amountPattern else { return false }
        return amount.firstMatch(in: line, range: range) != nil
    }
}
