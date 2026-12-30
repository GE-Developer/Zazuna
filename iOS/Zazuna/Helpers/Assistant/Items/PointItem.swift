//
//  PointItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PointItem: Identifiable, Equatable {
    let id: Int
    let kind: PointKind
    let title: [TokenSegment]
    let text: [TokenSegment]
}
