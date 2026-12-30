//
//  SyncPushSizer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum SyncPushSizer {
    private static let changeOverhead = 96
    private static let fieldOverhead = 8
    
    static func size(of change: SyncChange) -> Int {
        changeOverhead + size(of: change.fields ?? [:])
    }
    
    static func batches<Item>(of items: [Item], cap: Int, change: (Item) -> SyncChange) -> [[Item]] {
        var batches: [[Item]] = []
        var batch: [Item] = []
        var total = 0
        
        for item in items {
            let itemSize = size(of: change(item))
            
            if !batch.isEmpty, total + itemSize > cap {
                batches.append(batch)
                batch = []
                total = 0
            }
            
            batch.append(item)
            total += itemSize
        }
        
        if !batch.isEmpty {
            batches.append(batch)
        }
        
        return batches
    }
    
    private static func size(of fields: [String: SyncValue]) -> Int {
        fields.reduce(0) { $0 + $1.key.utf8.count + fieldOverhead + size(of: $1.value) }
    }
    
    private static func size(of value: SyncValue) -> Int {
        switch value {
        case .null: 4
        case .bool: 5
        case .int, .double: 24
        case .string(let text): text.utf8.count * 2 + 2
        case .array(let items): items.reduce(0) { $0 + size(of: $1) + 2 }
        case .object(let fields): size(of: fields)
        }
    }
}
