//
//  SearchRecord.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchRecord: Identifiable, Sendable, Equatable {
    var id: String {
        chargeDay.map { "\(recordID.uuidString)/\($0)" } ?? recordID.uuidString
    }
    
    let recordID: UUID
    let chargeDay: String?
    let day: Date
    let name: String
    let amount: Decimal
    let code: String
    let base: Decimal?
    let kind: CategoryKind
    let categoryID: UUID?
}
