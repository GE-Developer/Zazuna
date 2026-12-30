//
//  PaidPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaidPeriod: Identifiable, Hashable {
    var id: String {
        "\(payment.id.uuidString)-\(date.timeIntervalSinceReferenceDate)"
    }
    
    let payment: Payment
    let date: Date
}
