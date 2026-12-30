//
//  ImportRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ImportRecord: Codable, Identifiable, Sendable, Equatable {
    var spendIDs: [UUID]
    var incomeIDs: [UUID]
    var paymentIDs: [UUID]
    
    var count: Int {
        spendIDs.count + incomeIDs.count + paymentIDs.count
    }
    
    let id: UUID
    let date: Date
    let files: [String]
    
    mutating func remove(_ ids: [UUID]) {
        let removed = Set(ids)
        spendIDs.removeAll { removed.contains($0) }
        incomeIDs.removeAll { removed.contains($0) }
        paymentIDs.removeAll { removed.contains($0) }
    }
}
