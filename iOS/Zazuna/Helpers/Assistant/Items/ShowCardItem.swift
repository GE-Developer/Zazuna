//
//  ShowCardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowCardItem: Equatable {
    var id: UUID
    var summary: String
    var target: CardRowItem?
    var sections: [ShowSectionItem] = []
    var shownCount = 5
    var emptyText: String?
    var turnOn: CardButtonItem?
    var refresh: CardRefreshItem?
}
