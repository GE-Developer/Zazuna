//
//  SpendCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    func baseAmount(of spend: Spend, baseCode: String, convert: Conversion) -> Decimal? {
        if spend.currencyCode == baseCode { return spend.amount }
        if spend.baseCode == baseCode, let amount = spend.baseAmount { return amount }
        return convert(spend.amount, spend.currencyCode)
    }
    
    func summary(of spends: [Spend], baseCode: String, convert: Conversion) -> CostSummary {
        spends.reduce(into: CostSummary()) { summary, spend in
            if let amount = baseAmount(of: spend, baseCode: baseCode, convert: convert) {
                summary.amount += amount
            } else {
                summary.excludedCount += 1
            }
        }
    }
    
    func snapshot(of spend: Spend, baseCode: String, convert: Conversion) -> Spend {
        var spend = spend
        spend.baseCode = baseCode
        spend.baseAmount = spend.currencyCode == baseCode ? spend.amount : convert(spend.amount, spend.currencyCode)
        return spend
    }
    
    func category(of spend: Spend, in categories: [PaymentCategory]) -> PaymentCategory? {
        categories.category(id: spend.categoryID, kind: spend.kind.categoryKind)
    }
    
    func groups(
        of spends: [Spend],
        categories: [PaymentCategory],
        baseCode: String,
        convert: Conversion
    ) -> [(category: PaymentCategory?, summary: CostSummary)] {
        Dictionary(grouping: spends) { category(of: $0, in: categories) }
            .map { (category: $0.key, summary: summary(of: $0.value, baseCode: baseCode, convert: convert)) }
    }
}
