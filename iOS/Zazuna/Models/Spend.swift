//
//  Spend.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Spend: Identifiable, Hashable {
    var id = UUID()
    var kind = JournalKind.spending
    var amount: Decimal = 0
    var currencyCode: String
    var baseAmount: Decimal?
    var baseCode: String?
    var day = Calendar.zazuna.startOfDay(for: .now)
    var categoryID: UUID?
    var note = ""
    var planID: UUID?
    var planDay: String?
    var planAmount: Decimal?
    var keptPlanDay: String?
    var createdAt = Date.now
    var importDay: String?
}
