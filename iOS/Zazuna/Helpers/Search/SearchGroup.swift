//
//  SearchGroup.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchGroup: Identifiable, Sendable, Equatable {
    var change: Decimal? {
        compareTotal.map { total - $0 }
    }
    
    let id: String
    let categoryID: UUID?
    let start: Date?
    let name: String?
    let total: Decimal
    let count: Int
    let compareTotal: Decimal?
}
