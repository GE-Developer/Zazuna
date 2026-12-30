//
//  StarterSpec.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum StarterSpec: Equatable, Sendable {
    case context(AssistantEntry)
    case review(month: String)
    case categoryThisMonth(UUID)
    case assets
    case due
    case debts
    case goals
    case example(ExampleKind)
}
