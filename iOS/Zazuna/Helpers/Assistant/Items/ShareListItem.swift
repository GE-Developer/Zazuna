//
//  ShareListItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ShareListItem: Equatable {
    let rows: [ShareRowItem]
    let shownCount: Int
    let shares: [CostShare]
    let allShares: [CostShare]
    let rest: ShareRestItem?
}
