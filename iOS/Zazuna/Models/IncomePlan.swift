//
//  IncomePlan.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IncomePlan: Identifiable, Hashable, Recurring, Pausable {
    var id = UUID()
    var name = ""
    var amount: Decimal?
    var currencyCode: String
    var cycle = BillingCycle.monthly
    var firstDate = Calendar.zazuna.startOfDay(for: .now)
    var categoryID: UUID?
    var note = ""
    var isArchived = false
    var pauses: [PausePeriod] = []
    var skippedDays: Set<String> = []
    var goalSplits: [UUID: Decimal] = [:]
    var sortOrder = 0
    var createdAt = Date.now
    
    var lastDate: Date? {
        nil
    }
    
    mutating func skip(_ date: Date) {
        skippedDays.insert(Calendar.zazuna.dayString(from: date))
    }
    
    mutating func restore(_ date: Date) {
        skippedDays.remove(Calendar.zazuna.dayString(from: date))
    }
}
