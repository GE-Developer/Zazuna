//
//  PremiumTier.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PremiumTier: Int, Codable, CaseIterable, Comparable, Identifiable, Sendable {
    case free
    case premium
    case ultra
    
    var id: Int { rawValue }
    
    static func < (lhs: PremiumTier, rhs: PremiumTier) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
