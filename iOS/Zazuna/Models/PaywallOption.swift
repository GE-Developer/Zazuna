//
//  PaywallOption.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaywallOption: Identifiable, Equatable, Sendable {
    var id: PremiumProduct { product }
    
    let product: PremiumProduct
    let price: String
    let amount: Decimal
    let monthlyPrice: String?
    let trialDays: Int?
}
