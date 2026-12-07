//
//  MoneyStrings.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct MoneyStrings: Hashable {
    var spoken: String?
    
    var spokenText: String {
        spoken ?? full
    }
    
    let full: String
    let rounded: String
    let compact: String
    
    @MainActor
    static var unpriced: MoneyStrings {
        MoneyStrings(spoken: L10n("Amount.varies.spoken"), full: L10n("Amount.varies"), rounded: L10n("Amount.varies"), compact: "—")
    }
    
    @MainActor
    static var noValue: MoneyStrings {
        MoneyStrings(spoken: L10n("Assets.noValue"), full: "—", rounded: "—", compact: "—")
    }
}
