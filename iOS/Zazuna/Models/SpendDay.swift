//
//  SpendDay.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct SpendDay: Identifiable, Hashable {
    let id: String
    let title: String
    let total: MoneyStrings
    let items: [SpendItem]
}
