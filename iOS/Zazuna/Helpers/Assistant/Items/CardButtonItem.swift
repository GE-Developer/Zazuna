//
//  CardButtonItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CardButtonItem: Equatable {
    let title: String
    let label: String
    let tap: CardTap
    let isDestructive: Bool
    let isProminent: Bool
    let isEnabled: Bool
    
    init(title: String, label: String? = nil, tap: CardTap, isDestructive: Bool = false, isProminent: Bool = false, isEnabled: Bool = true) {
        self.title = title
        self.label = label ?? title
        self.tap = tap
        self.isDestructive = isDestructive
        self.isProminent = isProminent
        self.isEnabled = isEnabled
    }
}
