//
//  LedgerGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct LedgerGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let total: MoneyStrings
    let items: [LedgerItem]
}
