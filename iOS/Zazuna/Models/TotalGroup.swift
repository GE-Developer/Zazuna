//
//  TotalGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct TotalGroup<Item: Hashable>: Identifiable, Hashable {
    let id: String
    let title: String
    let total: MoneyStrings
    let items: [Item]
}
