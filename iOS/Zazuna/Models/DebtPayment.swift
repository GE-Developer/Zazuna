//
//  DebtPayment.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DebtPayment: Identifiable, Hashable {
    var id = UUID()
    var debtID: UUID
    var amount: Decimal = 0
    var currencyCode: String
    var day = Calendar.zazuna.startOfDay(for: .now)
    var note = ""
    var createdAt = Date.now
}
