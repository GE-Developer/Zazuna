//
//  PremiumState.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum PremiumState: Equatable, Sendable {
    case lifetime
    case renewing(PremiumPeriod)
    case trial(until: Date)
    case ending(Date)
    case familyShared
    case paymentIssue
    case gift(until: Date?)
}
