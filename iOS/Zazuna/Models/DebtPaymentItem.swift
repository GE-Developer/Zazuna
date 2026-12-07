//
//  DebtPaymentItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtPaymentItem: Identifiable, Hashable {
    let payment: DebtPayment
    let title: String
    let subtitle: String?
    let amount: MoneyStrings
    let accessibilityLabel: String
    
    var id: UUID { payment.id }
}
