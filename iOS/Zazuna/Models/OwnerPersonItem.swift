//
//  OwnerPersonItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OwnerPersonItem: Identifiable {
    var isSubscribed: Bool {
        plan == .premium || plan == .ultra
    }
    
    let id: UUID
    let place: String
    let title: String
    let subtitle: String
    let plan: OwnerPlan?
    let cost: MoneyStrings?
    let tokens: String?
    let accessibilityLabel: String
}
