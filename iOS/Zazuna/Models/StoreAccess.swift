//
//  StoreAccess.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct StoreAccess: Equatable, Sendable {
    let tier: PremiumTier
    let expiresAt: Date?
    let willRenew: Bool
}
