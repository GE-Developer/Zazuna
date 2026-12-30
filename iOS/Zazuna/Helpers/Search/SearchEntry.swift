//
//  SearchEntry.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SearchEntry: Identifiable, Sendable, Equatable {
    var id: String {
        record.id
    }
    
    let record: SearchRecord
    let times: Int
    let total: Decimal
}
