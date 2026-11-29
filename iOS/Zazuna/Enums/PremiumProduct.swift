//
//  PremiumProduct.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PremiumProduct: CaseIterable, Identifiable {
    case lifetime
    case monthly
    
    var id: String {
        switch self {
        case .lifetime: Plist.get(.lifetimePurchase)
        case .monthly: Plist.get(.monthlySubscription)
        }
    }
    
    init?(productID: String) {
        guard let product = Self.allCases.first(where: { $0.id == productID }) else { return nil }
        self = product
    }
}
