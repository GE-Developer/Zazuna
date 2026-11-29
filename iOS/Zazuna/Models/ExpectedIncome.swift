//
//  ExpectedIncome.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ExpectedIncome: Identifiable, Hashable {
    let plan: IncomePlan
    let date: Date
    
    var id: String {
        "\(plan.id.uuidString)-\(day)"
    }
    
    var day: String {
        Calendar.zazuna.dayString(from: date)
    }
}
