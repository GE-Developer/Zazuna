//
//  PremiumPlan.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import StoreKit

struct PremiumPlan: Identifiable {
    let kind: PremiumProduct
    let product: Product
    
    var id: PremiumProduct { kind }
    var price: String { product.displayPrice }
}
