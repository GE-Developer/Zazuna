//
//  MoneyStrings.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct MoneyStrings: Hashable {
    let full: String
    let rounded: String
    let compact: String
    
    @MainActor
    static var unpriced: MoneyStrings {
        MoneyStrings(full: L10n("Amount.varies"), rounded: L10n("Amount.varies"), compact: "—")
    }
}
