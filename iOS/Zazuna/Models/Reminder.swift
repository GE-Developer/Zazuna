//
//  Reminder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Reminder: Identifiable, Hashable {
    var id: String { "\(payment.id.uuidString)-\(Calendar.zazuna.dayString(from: dueDate))" }
    
    var isOnDueDay: Bool {
        Calendar.zazuna.isDate(fireDate, inSameDayAs: dueDate)
    }
    
    let payment: Payment
    let dueDate: Date
    let fireDate: Date
}
