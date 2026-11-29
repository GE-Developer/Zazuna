//
//  PaymentSorter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PaymentSorter {
    var calendar = Calendar.zazuna
    
    func sorted(
        _ items: [PaymentItem],
        by sort: PaymentSort,
        today: Date,
        convert: TotalsCalculator.Conversion
    ) -> [PaymentItem] {
        let byName = items.sorted {
            $0.payment.name.localizedStandardCompare($1.payment.name) == .orderedAscending
        }
        
        switch sort {
        case .custom:
            return byName.sorted { $0.payment.sortOrder < $1.payment.sortOrder }
        case .dueDate:
            return byName.sorted { $0.dueDate ?? .distantFuture < $1.dueDate ?? .distantFuture }
        case .name:
            return byName
        case .startDate:
            return byName.sorted { $0.payment.firstBillDate < $1.payment.firstBillDate }
        case .lowestCost, .highestCost:
            let totals = TotalsCalculator(calendar: calendar)
            let costs = byName.map { item in
                (item: item, cost: totals.cost(of: item.payment, mode: .timeAdjusted, period: .month, today: today, convert: convert))
            }
            let priced = costs.compactMap { pair in pair.cost.map { (item: pair.item, cost: $0) } }
            let ordered = priced.sorted { sort == .lowestCost ? $0.cost < $1.cost : $0.cost > $1.cost }
            return ordered.map(\.item) + costs.filter { $0.cost == nil }.map(\.item)
        }
    }
}
