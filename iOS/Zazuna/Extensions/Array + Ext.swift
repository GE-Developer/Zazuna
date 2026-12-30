//
//  Array + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

extension Array {
    func moved(from offsets: IndexSet, to destination: Int) -> Self {
        let moving = offsets.map { self[$0] }
        let target = destination - offsets.filter { $0 < destination }.count
        
        var result = indices.filter { !offsets.contains($0) }.map { self[$0] }
        result.insert(contentsOf: moving, at: target)
        return result
    }
    
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: Swift.max(size, 1)).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}

extension Array where Element == Decimal {
    var average: Decimal {
        isEmpty ? 0 : reduce(0, +) / Decimal(count)
    }
}

extension Array where Element == PaymentCategory {
    func category(id: UUID?, kind: CategoryKind) -> PaymentCategory? {
        first { $0.id == id && $0.kind == kind }
    }
}
