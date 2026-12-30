//
//  SignPlacement.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SignPlacement {
    var isBesideUnit: Bool {
        guard locale.language.characterDirection == .rightToLeft else { return false }
        
        let formatter = NumberFormatter()
        formatter.locale = locale
        return formatter.minusSign.hasPrefix(leftToRightMark)
    }
    
    let locale: Locale
    
    private let leftToRightMark = "\u{200E}"
}
