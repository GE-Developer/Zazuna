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
        let byID = Dictionary(items.map { ($0.id, $0) }) { first, _ in first }
        
        return sorted(items.map(\.payment), by: sort, today: today, convert: convert) { byID[$0.id]?.dueDate }
            .compactMap { byID[$0.id] }
    }
    
    func sorted(
        _ payments: [Payment],
        by sort: PaymentSort,
        today: Date,
        convert: TotalsCalculator.Conversion,
        dueDate: (Payment) -> Date?
    ) -> [Payment] {
        let byName = payments.sorted {
            $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        
        switch sort {
        case .custom:
            return byName.sorted { $0.sortOrder < $1.sortOrder }
        case .dueDate:
            return byName.sorted { dueDate($0) ?? .distantFuture < dueDate($1) ?? .distantFuture }
        case .name:
            return byName
        case .startDate:
            return byName.sorted { $0.firstBillDate < $1.firstBillDate }
        case .lowestCost, .highestCost:
            let totals = TotalsCalculator(calendar: calendar)
            let costs = byName.map { payment in
                (payment: payment, cost: totals.cost(of: payment, mode: .timeAdjusted, period: .month, today: today, convert: convert))
            }
            let priced = costs.compactMap { pair in pair.cost.map { (payment: pair.payment, cost: $0) } }
            let ordered = priced.sorted { sort == .lowestCost ? $0.cost < $1.cost : $0.cost > $1.cost }
            return ordered.map(\.payment) + costs.filter { $0.cost == nil }.map(\.payment)
        }
    }
}
