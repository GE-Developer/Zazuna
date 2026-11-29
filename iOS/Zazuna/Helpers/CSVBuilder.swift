//
//  CSVBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CSVBuilder {
    var locale = Locale.current
    
    private var separator: String {
        decimalSeparator == "," ? ";" : ","
    }
    
    private var decimalSeparator: String {
        locale.decimalSeparator == "," ? "," : "."
    }
    
    private let byteOrderMark = "\u{FEFF}"
    private let lineEnd = "\r\n"
    private let formulaStarts: Set<Character> = ["=", "+", "-", "@", "\t", "\r"]
    
    func text(header: [String], rows: [[String]]) -> String {
        let lines = ([header] + rows).map { $0.map { escaped(protected($0)) }.joined(separator: separator) }
        return byteOrderMark + lines.joined(separator: lineEnd) + lineEnd
    }
    
    func fileName(_ subject: String, today: Date) -> String {
        "Zazuna-\(safe(subject))-\(Calendar.zazuna.dayString(from: today)).csv"
    }
    
    func number(_ amount: Decimal) -> String {
        "\(amount)".replacing(".", with: decimalSeparator)
    }
    
    private func protected(_ value: String) -> String {
        guard let first = value.first, formulaStarts.contains(first), !isNumber(value) else { return value }
        return "'" + value
    }
    
    private func isNumber(_ value: String) -> Bool {
        let digits = value.dropFirst()
        return ["+", "-"].contains(value.first) && !digits.isEmpty && digits.allSatisfy { $0.isNumber || $0 == "." || $0 == "," }
    }
    
    private func safe(_ subject: String) -> String {
        subject.split { !($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }.joined(separator: "-")
    }
    
    private func escaped(_ value: String) -> String {
        guard value.contains(where: { separator.contains($0) || $0 == "\"" || $0.isNewline }) else { return value }
        return "\"\(value.replacing("\"", with: "\"\""))\""
    }
}
