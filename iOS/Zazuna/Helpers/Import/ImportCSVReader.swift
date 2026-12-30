//
//  ImportCSVReader.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportCSVReader: Sendable {
    var maxRows = 200_000
    var maxBytes = 50_000_000
    
    private let delimiters: [Character] = [",", ";", "\t", "|"]
    private let sniffLines = 30
    private let utf8ByteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
    private let utf16ByteOrderMarks: [[UInt8]] = [[0xFF, 0xFE], [0xFE, 0xFF]]
    
    func table(from data: Data, name: String) throws(ImportFileError) -> ImportTable {
        guard data.count <= maxBytes else { throw .tooLarge }
        guard let text = decode(data) else { throw .unreadable }
        let delimiter = guessDelimiter(in: text)
        let rows = parse(text, delimiter: delimiter)
            .map { row in row.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }
            .filter { row in row.contains { !$0.isEmpty } }
        guard !rows.isEmpty else { throw .empty }
        guard rows.count <= maxRows else { throw .tooLarge }
        return ImportTable(name: name, rows: rows)
    }
    
    func decode(_ data: Data) -> String? {
        if data.starts(with: utf8ByteOrderMark) {
            return String(data: data.dropFirst(utf8ByteOrderMark.count), encoding: .utf8)
        }
        if utf16ByteOrderMarks.contains(where: { data.starts(with: $0) }) {
            return String(data: data, encoding: .utf16)
        }
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        let cyrillic = String(data: data, encoding: .windowsCP1251)
        let latin = String(data: data, encoding: .windowsCP1252)
        guard let cyrillic else { return latin }
        guard let latin else { return cyrillic }
        return cyrillicShare(cyrillic) > 0.5 ? cyrillic : latin
    }
    
    func guessDelimiter(in text: String) -> Character {
        let lines = text.split(whereSeparator: \.isNewline).prefix(sniffLines).map { String($0) }
        guard !lines.isEmpty else { return "," }
        
        var best: (delimiter: Character, score: Int) = (",", -1)
        for delimiter in delimiters {
            let counts = lines.map { count(of: delimiter, outsideQuotesIn: $0) }.filter { $0 > 0 }
            guard let mode = Dictionary(grouping: counts, by: { $0 }).max(by: { ($0.value.count, $0.key) < ($1.value.count, $1.key) }) else { continue }
            let score = mode.value.count * 100 + mode.key
            if score > best.score {
                best = (delimiter, score)
            }
        }
        return best.delimiter
    }
    
    func parse(_ text: String, delimiter: Character) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var isQuoted = false
        var iterator = text.makeIterator()
        var pending: Character?
        
        func next() -> Character? {
            if let character = pending {
                pending = nil
                return character
            }
            return iterator.next()
        }
        
        while let character = next() {
            if isQuoted {
                if character == "\"" {
                    if let following = next() {
                        if following == "\"" {
                            field.append("\"")
                        } else {
                            isQuoted = false
                            pending = following
                        }
                    } else {
                        isQuoted = false
                    }
                } else {
                    field.append(character)
                }
                continue
            }
            
            switch character {
            case "\"" where field.isEmpty:
                isQuoted = true
            case delimiter:
                row.append(field)
                field = ""
            case "\n", "\r", "\r\n":
                row.append(field)
                rows.append(row)
                row = []
                field = ""
            default:
                field.append(character)
            }
        }
        
        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }
        return rows
    }
    
    private func count(of delimiter: Character, outsideQuotesIn line: String) -> Int {
        var count = 0
        var isQuoted = false
        for character in line {
            if character == "\"" {
                isQuoted.toggle()
            } else if character == delimiter, !isQuoted {
                count += 1
            }
        }
        return count
    }
    
    private func cyrillicShare(_ text: String) -> Double {
        var letters = 0
        var cyrillic = 0
        for scalar in text.unicodeScalars where scalar.value > 0x7F && CharacterSet.letters.contains(scalar) {
            letters += 1
            if (0x0400...0x04FF).contains(scalar.value) {
                cyrillic += 1
            }
        }
        return letters == 0 ? 0 : Double(cyrillic) / Double(letters)
    }
}
