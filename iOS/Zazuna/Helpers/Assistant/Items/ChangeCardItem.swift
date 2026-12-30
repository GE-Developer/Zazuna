//
//  ChangeCardItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ChangeCardItem: Equatable {
    let id: UUID
    let summary: String
    let target: CardRowItem?
    let title: String?
    let lines: [ChangeLineItem]
    let status: CardStatusItem?
    let button: CardButtonItem?
}
