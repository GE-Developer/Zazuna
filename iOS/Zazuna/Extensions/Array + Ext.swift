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
}

extension Array where Element == PaymentCategory {
    func category(id: UUID?, kind: CategoryKind) -> PaymentCategory? {
        first { $0.id == id && $0.kind == kind }
    }
}
