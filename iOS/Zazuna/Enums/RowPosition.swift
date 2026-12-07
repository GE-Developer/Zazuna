//
//  RowPosition.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum RowPosition {
    case single
    case first
    case middle
    case last
    
    var roundsTop: Bool {
        self == .single || self == .first
    }
    
    var roundsBottom: Bool {
        self == .single || self == .last
    }
    
    init(index: Int, count: Int) {
        switch (index <= 0, index >= count - 1) {
        case (true, true): self = .single
        case (true, false): self = .first
        case (false, true): self = .last
        case (false, false): self = .middle
        }
    }
    
    init<Item: Identifiable>(of item: Item, in items: [Item]) {
        self.init(index: items.firstIndex { $0.id == item.id } ?? 0, count: items.count)
    }
}
