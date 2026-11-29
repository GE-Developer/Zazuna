//
//  PaidPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaidPeriod: Identifiable, Hashable {
    let payment: Payment
    let date: Date
    
    var id: String {
        "\(payment.id.uuidString)-\(date.timeIntervalSinceReferenceDate)"
    }
}
