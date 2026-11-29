//
//  FlowMonth.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct FlowMonth: Equatable {
    var amounts: [FlowKey: Decimal] = [:]
    var income = CostSummary()
    var outgoing = CostSummary()
    var setAside: Decimal = 0
    var excluded: Set<UUID> = []
    var unpriced: Set<UUID> = []
    var start: Date
    
    func amount(where isIncluded: (FlowKey) -> Bool) -> Decimal {
        amounts.reduce(0) { isIncluded($1.key) ? $0 + $1.value : $0 }
    }
}
