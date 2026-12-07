//
//  Debt.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Debt: Identifiable, Hashable {
    var id = UUID()
    var name = ""
    var category = DebtCategory.loan
    var amount: Decimal = 0
    var currencyCode: String
    var dueDate: Date?
    var note = ""
    var createdAt = Date.now
}
