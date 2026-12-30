//
//  ChatTitle.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum ChatTitle {
    private static let limit = 60
    private static let ellipsis = "…"
    
    static func make(from text: String) -> String {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines).split { $0.isNewline }.first ?? ""
        let title = line.split { $0.isWhitespace }.joined(separator: " ")
        guard title.count > limit else { return title }
        
        let end = title.index(title.startIndex, offsetBy: limit)
        var wordEnd: String.Index?
        
        title.enumerateSubstrings(in: title.startIndex..<title.endIndex, options: [.byWords, .substringNotRequired]) { _, range, _, stop in
            if range.upperBound <= end {
                wordEnd = range.upperBound
            } else {
                stop = true
            }
        }
        
        guard let cut = wordEnd else { return String(title[..<end]) + ellipsis }
        return String(title[..<cut])
    }
}
