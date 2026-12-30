//
//  String + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension String {
    var nonEmpty: String? {
        isEmpty ? nil : self
    }
    
    var singleLine: String {
        split(whereSeparator: \.isNewline).joined(separator: " ")
    }
    
    var unbroken: String {
        replacingOccurrences(of: " ", with: "\u{00A0}")
    }
    
    var folded: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
    
    var searchKey: String {
        folded.filter { $0.isLetter || $0.isNumber }
    }
    
    var lettersKey: String {
        folded.filter(\.isLetter)
    }
    
    func capitalizedFirst(with locale: Locale) -> String {
        prefix(1).capitalized(with: locale) + dropFirst()
    }
}
