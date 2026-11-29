//
//  FlowFocus.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct FlowFocus: Equatable {
    let title: String
    let color: ShareColor
    let keys: Set<FlowKey>
    
    func contains(_ key: FlowKey) -> Bool {
        keys.contains(key)
    }
}
