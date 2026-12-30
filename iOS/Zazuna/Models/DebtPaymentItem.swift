//
//  DebtPaymentItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtPaymentItem: Identifiable, Hashable {
    var subtitle: String?
    var accessibilityLabel: String
    
    var id: UUID { payment.id }
    
    let payment: DebtPayment
    let title: String
    let amount: MoneyStrings
}
