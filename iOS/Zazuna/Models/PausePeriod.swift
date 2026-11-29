//
//  PausePeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PausePeriod: Hashable {
    let start: Date
    var end: Date?
    
    func contains(_ date: Date) -> Bool {
        date >= start && end.map { date < $0 } ?? true
    }
}
