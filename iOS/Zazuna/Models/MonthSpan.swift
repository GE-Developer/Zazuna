//
//  MonthSpan.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct MonthSpan: Hashable {
    var count: Int {
        last - first + 1
    }
    
    var numbers: ClosedRange<Int> {
        first...max(first, last)
    }
    
    let first: Int
    let last: Int
    
    func contains(_ month: Int) -> Bool {
        first <= month && month <= last
    }
    
    func shifted(by months: Int) -> MonthSpan {
        MonthSpan(first: first + months, last: last + months)
    }
}
