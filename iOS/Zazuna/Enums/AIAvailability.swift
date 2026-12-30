//
//  AIAvailability.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AIAvailability: Equatable {
    case hidden
    case paywall
    case updateRequired
    case unavailable
    case resting(Date?)
    case exhausted(AIUsage, plan: String?)
    case needsConsent
    case ready(AIUsage?)
}
