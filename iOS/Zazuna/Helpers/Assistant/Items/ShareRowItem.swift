//
//  ShareRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShareRowItem: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let category: PaymentCategory?
    let color: ShareColor
    let amount: MoneyStrings
    let isIncome: Bool
    let route: RecordsRoute?
    let label: String
}
