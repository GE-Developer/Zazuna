//
//  PaymentDue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentDue: Codable, Hashable, Identifiable {
    let paymentID: UUID
    let name: String
    let amount: Decimal?
    let currencyCode: String
    
    let baseAmount: Decimal?
    
    let day: String
    let isPaid: Bool?
    
    let colorHex: String?
    let iconValue: String?
    
    var id: String {
        paymentID.uuidString + day
    }
    
    var icon: PaymentIcon {
        PaymentIcon(storedValue: iconValue)
    }
}
