//
//  ShowSectionItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShowSectionItem: Identifiable, Equatable {
    let id: Int
    var verdict: String?
    var title: String?
    var total: MoneyStrings?
    var notes: [String] = []
    var period: CardPeriodItem?
    var figures: [CardFigureItem] = []
    var rows: [CardRowItem]
    var moreTitle: String
    var leftNote: String?
    var screen: LinkCard?
    var screenTitle: String
}
