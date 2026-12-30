//
//  AnswerCardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AnswerCardItem: Equatable {
    let id: UUID
    let summary: String
    let title: String
    let total: MoneyStrings?
    let period: CardPeriodItem
    let notes: [String]
    let figures: [CardFigureItem]
    let filters: [CardChipItem]
    let categories: ShareListItem?
    let groups: [CardGroupItem]
    let moreTitle: String
    let rows: [CardRowItem]
    let all: RecordsLink?
    let recordsHint: String
    let emptyText: String?
    let refresh: CardRefreshItem?
}
