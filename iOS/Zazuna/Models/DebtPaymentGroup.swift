//
//  DebtPaymentGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct DebtPaymentGroup: Identifiable, Hashable {
    let id: String
    let title: String
    let total: MoneyStrings
    let items: [DebtPaymentItem]
}
