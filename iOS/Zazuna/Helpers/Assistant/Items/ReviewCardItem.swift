//
//  ReviewCardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReviewCardItem: Equatable {
    let id: UUID
    let summary: String
    let title: String
    let period: CardPeriodItem
    let total: MoneyStrings?
    let notes: [String]
    let figures: [CardFigureItem]
    let categories: ShareListItem?
    let recordsHint: String
    let emptyText: String?
    let months: [ReviewMonthItem]
    let ageText: String?
    let againTitle: String
    let question: String
}
