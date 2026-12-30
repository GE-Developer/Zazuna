//
//  AmountParser.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AmountParser {
    private var separator: String {
        locale.decimalSeparator ?? "."
    }
    
    let locale: Locale
    let digits: [String]
    
    private static let wholeDigits = 12
    private static let marks = ",.٫"
    private static let groupMarks = "٬'’"
    
    init(locale: Locale) {
        self.locale = locale
        digits = (0...9).map { $0.formatted(.number.locale(locale)) }
    }
    
    func amount(from text: String) -> Decimal? {
        let compact = text.filter { !$0.isWhitespace && !Self.groupMarks.contains($0) }
        let decimalIndex = decimalSeparatorIndex(in: compact)
        let whole = compact[..<(decimalIndex ?? compact.endIndex)]
        let fraction = decimalIndex.map { compact[compact.index(after: $0)...] } ?? ""
        let groups = whole.split(omittingEmptySubsequences: false) { isMark($0) }
        let digitCount = latin(whole).count + latin(fraction).count
        
        guard
            compact.allSatisfy({ Self.digit(of: $0) != nil || isMark($0) }),
            (1...16).contains(digitCount),
            groups.dropFirst().allSatisfy({ $0.count == 3 }),
            !fraction.contains(where: { isMark($0) })
        else { return nil }
        
        let number = latin(fraction).isEmpty ? latin(whole) : latin(whole) + "." + latin(fraction)
        return Decimal(string: number, locale: .posix)
    }
    
    func sanitized(_ text: String, fractionDigits: Int) -> String {
        let decimalIndex = decimalSeparatorIndex(in: text)
        var whole = ""
        var fraction = ""
        
        for (index, character) in zip(text.indices, text) {
            guard let digit = Self.digit(of: character) else { continue }
            
            if let decimalIndex, index > decimalIndex {
                fraction += digits[digit]
            } else {
                whole += digits[digit]
            }
        }
        
        whole = String(whole.prefix(Self.wholeDigits))
        guard decimalIndex != nil, fractionDigits > 0 else { return whole }
        return whole + separator + fraction.prefix(fractionDigits)
    }
    
    func text(from amount: Decimal?) -> String {
        amount.map { value in "\(value)".map { localized($0) }.joined() } ?? ""
    }
    
    private func isMark(_ character: Character) -> Bool {
        Self.marks.contains(character) || separator.contains(character)
    }
    
    private func latin(_ text: Substring) -> String {
        text.compactMap { Self.digit(of: $0) }.map { String($0) }.joined()
    }
    
    private func localized(_ character: Character) -> String {
        guard character != "." else { return separator }
        return Self.digit(of: character).map { digits[$0] } ?? String(character)
    }
    
    private func decimalSeparatorIndex(in text: String) -> String.Index? {
        guard let index = text.lastIndex(where: { isMark($0) }) else { return nil }
        
        let parts = text.split(separator: text[index], omittingEmptySubsequences: false)
        let isForeign = String(text[index]) != separator
        let groupsThousands = parts.dropFirst().allSatisfy { part in
            part.filter { Self.digit(of: $0) != nil }.count == 3
        }
        
        if parts.count > 2 {
            return groupsThousands ? nil : text.firstIndex(of: text[index])
        }
        
        return isForeign && groupsThousands ? nil : index
    }
    
    private static func digit(of character: Character) -> Int? {
        guard character.unicodeScalars.count == 1, character.unicodeScalars.first?.properties.numericType == .decimal else { return nil }
        return character.wholeNumberValue
    }
}
