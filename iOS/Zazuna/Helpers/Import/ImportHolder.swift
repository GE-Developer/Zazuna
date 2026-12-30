//
//  ImportHolder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum ImportHolder {
    static let placeholder = "[HOLDER]"
    
    private static let minNameLength = 3
    
    static func replace(_ names: [String], in text: String) -> String {
        var result = text
        for name in names {
            for variant in variants(of: name) where variant.count >= minNameLength {
                result = result.replacingOccurrences(of: variant, with: placeholder, options: [.caseInsensitive, .diacriticInsensitive])
            }
        }
        return result
    }
    
    private static func variants(of name: String) -> [String] {
        let words = name.split(whereSeparator: \.isWhitespace).map { String($0) }
        guard words.count > 1 else { return [name.trimmingCharacters(in: .whitespaces)] }
        return [words.joined(separator: " "), words.reversed().joined(separator: " ")]
    }
}
