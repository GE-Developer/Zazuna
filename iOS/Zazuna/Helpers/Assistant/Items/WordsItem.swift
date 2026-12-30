//
//  WordsItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WordsItem: Equatable {
    let id: UUID
    let paragraphs: [[TokenSegment]]
    let points: [PointItem]
    let leads: Bool
    let disclaimer: String?
    let text: String
    let label: String
}
