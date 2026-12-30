//
//  CardRowItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct CardRowItem: Identifiable, Equatable {
    var openedRef: TargetRef? {
        switch content {
        case .value, .record, .deleted: nil
        default: ref
        }
    }
    
    var isDeleted: Bool {
        if case .deleted = content { return true }
        return false
    }
    
    var isLocked: Bool {
        if case .locked = content { return true }
        return false
    }
    
    var isHistory: Bool {
        switch content {
        case .charge, .receipt: true
        default: false
        }
    }
    
    let id: Int
    let ref: TargetRef?
    let name: String
    let content: CardRowContent
}
