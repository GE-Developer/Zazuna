//
//  DraftRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftRowItem: Identifiable, Equatable {
    let id: Int
    let type: DraftType
    let category: PaymentCategory?
    let service: ServicePreset?
    let title: String
    let details: [String]
    let marks: [String]
    let amount: MoneyStrings?
    let day: String?
    let record: CardRowItem?
    let status: CardStatusItem?
    let button: CardButtonItem?
    let isGoalNeeded: Bool
}
