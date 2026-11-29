//
//  MonthProgress.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct MonthProgress: Equatable {
    var left = CostSummary()
    var paidCount = 0
    var totalCount = 0
    
    var fraction: Double {
        totalCount > 0 ? Double(paidCount) / Double(totalCount) : 0
    }
}
