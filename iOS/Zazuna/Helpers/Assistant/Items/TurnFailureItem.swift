//
//  TurnFailureItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct TurnFailureItem: Equatable {
    let questionID: UUID
    let title: String
    let reason: String?
    let actionTitle: String?
    let opensPaywall: Bool
    let isQuiet: Bool
}
