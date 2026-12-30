//
//  CardChipItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CardChipItem: Identifiable, Equatable {
    let id: Int
    let title: String
    let label: String
    let op: AssistantOp
    let isSelected: Bool
    
    init(id: Int, title: String, label: String? = nil, op: AssistantOp, isSelected: Bool = false) {
        self.id = id
        self.title = title
        self.label = label ?? title
        self.op = op
        self.isSelected = isSelected
    }
}
