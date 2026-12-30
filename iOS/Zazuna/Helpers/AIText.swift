//
//  AIText.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AIText {
    static func clean(_ text: String, limit: Int) -> String {
        let single = text.unicodeScalars.map { CharacterSet.controlCharacters.contains($0) || $0 == "\u{2028}" || $0 == "\u{2029}" ? " " : String($0) }.joined()
        var name = single.trimmingCharacters(in: .whitespacesAndNewlines)
        while name.utf16.count > limit {
            name.removeLast()
        }
        return name.trimmingCharacters(in: .whitespaces)
    }
}
