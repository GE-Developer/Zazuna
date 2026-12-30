//
//  StoreSubscription.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct StoreSubscription: Equatable, Sendable {
    let product: PremiumProduct
    let expiresAt: Date?
    let willRenew: Bool
    let isFamilyShared: Bool
    let isTrial: Bool
    let hasBillingIssue: Bool
}
