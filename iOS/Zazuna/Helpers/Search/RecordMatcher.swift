//
//  RecordMatcher.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct RecordMatcher: Sendable {
    private struct Phrase: Sendable {
        let line: String
        let letters: String
    }
    
    var isEmpty: Bool {
        phrases.isEmpty && symbols.isEmpty
    }
    
    private let phrases: [Phrase]
    private let symbols: [String]
    
    private static let wholeWordLetters = 3
    private static let emojiStyle: Unicode.Scalar = "\u{FE0F}"
    private static let arabicArticle = "ال"
    private static let unspacedScripts: [ClosedRange<UInt32>] = [0x0E00...0x0EFF, 0x1000...0x109F, 0x1780...0x17FF, 0x3040...0x30FF]
    
    init(words: [String]) {
        phrases = words.compactMap { word in
            let parts = Self.parts(of: word)
            guard let last = parts.last else { return nil }
            
            let isWhole = last.decomposedStringWithCanonicalMapping.unicodeScalars.count <= Self.wholeWordLetters
            return Phrase(line: Self.line(of: parts) + (isWhole ? " " : ""), letters: parts.joined())
        }
        symbols = words
            .filter { Self.parts(of: $0).isEmpty }
            .compactMap { Self.withoutEmojiStyle($0).trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty }
    }
    
    func matches(_ texts: [String]) -> Bool {
        guard !isEmpty else { return false }
        
        return texts.contains { text in
            let parts = Self.parts(of: text)
            let line = Self.line(of: parts) + " "
            return phrases.contains { line.contains($0.line) || Self.isSpelled($0.letters, by: parts) } || hasSymbol(in: text)
        }
    }
    
    private func hasSymbol(in text: String) -> Bool {
        guard !symbols.isEmpty else { return false }
        
        let plain = Self.withoutEmojiStyle(text)
        return symbols.contains { plain.contains($0) }
    }
    
    private static func isSpelled(_ letters: String, by parts: [String]) -> Bool {
        parts.indices.contains { start in
            var rest = letters[...]
            for part in parts[start...] {
                guard rest.hasPrefix(part) else { return false }
                
                rest = rest.dropFirst(part.count)
                if rest.isEmpty { return true }
            }
            return false
        }
    }
    
    private static func parts(of text: String) -> [String] {
        text.folded
            .map { isUnspaced($0) ? " \($0) " : String($0) }
            .joined()
            .split { !$0.isLetter && !$0.isNumber }
            .map { withoutArticle($0) }
    }
    
    private static func line(of parts: [String]) -> String {
        parts.map { " \($0)" }.joined()
    }
    
    private static func withoutArticle(_ word: Substring) -> String {
        let hasArticle = word.hasPrefix(arabicArticle) && word.count > arabicArticle.count + 1
        return String(hasArticle ? word.dropFirst(arabicArticle.count) : word)
    }
    
    private static func withoutEmojiStyle(_ text: String) -> String {
        String(text.unicodeScalars.filter { $0 != emojiStyle })
    }
    
    private static func isUnspaced(_ character: Character) -> Bool {
        character.unicodeScalars.contains { scalar in
            scalar.properties.isIdeographic || unspacedScripts.contains { $0.contains(scalar.value) }
        }
    }
}
