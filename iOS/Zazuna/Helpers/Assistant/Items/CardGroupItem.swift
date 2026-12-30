//
//  CardGroupItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CardGroupItem: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let amount: MoneyStrings
    let change: String?
    let category: PaymentCategory?
    let color: ShareColor?
    let isIncome: Bool
    let route: RecordsRoute?
}
