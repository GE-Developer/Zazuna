//
//  PausePeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PausePeriod: Hashable {
    var end: Date?
    
    let start: Date
    
    init(start: Date, end: Date? = nil) {
        self.start = start
        self.end = end
    }
    
    func contains(_ date: Date) -> Bool {
        date >= start && end.map { date < $0 } ?? true
    }
}
