//
//  PremiumRules.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PremiumRules {
    static let freePayments = 2
    static let freeAssets = 1
    static let freeGoals = 1
    static let freeDebts = 1
    static let freeTrendMonths = 6
    
    static func available<Item>(_ items: [Item], limit: Int, isPremium: Bool) -> [Item] {
        isPremium ? items : Array(items.prefix(limit))
    }
    
    static func canAddPayment(to count: Int, isPremium: Bool) -> Bool {
        isPremium || count < freePayments
    }
    
    static func canAddAsset(to count: Int, isPremium: Bool) -> Bool {
        isPremium || count < freeAssets
    }
    
    static func canAddGoal(to count: Int, isPremium: Bool) -> Bool {
        isPremium || count < freeGoals
    }
    
    static func canAddDebt(to count: Int, isPremium: Bool) -> Bool {
        isPremium || count < freeDebts
    }
}
