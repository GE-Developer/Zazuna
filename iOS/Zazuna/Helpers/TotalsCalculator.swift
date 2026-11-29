//
//  TotalsCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct TotalsCalculator {
    typealias Conversion = (_ amount: Decimal, _ code: String) -> Decimal?
    
    var calendar = Calendar.zazuna
    
    func summary(
        of payments: [Payment],
        mode: CostMode,
        period: CostPeriod,
        today: Date,
        convert: Conversion
    ) -> CostSummary {
        payments.reduce(into: CostSummary()) { summary, payment in
            add(
                cost(of: payment, mode: mode, period: period, today: today, convert: convert),
                prices: prices(of: payment, mode: mode, period: period, today: today),
                code: payment.currencyCode,
                to: &summary,
                convert: convert
            )
        }
    }
    
    func summary(of plans: [IncomePlan], period: CostPeriod, today: Date, convert: Conversion) -> CostSummary {
        let recurrence = RecurrenceCalculator(calendar: calendar)
        
        return plans.reduce(into: CostSummary()) { summary, plan in
            let isOver = plan.isArchived || recurrence.nextDueDate(for: plan, from: today) == nil
            let prices = isOver ? [] : [plan.amount]
            let cost = sum(of: prices, code: plan.currencyCode, convert: convert).map { sum in
                sum * plan.cycle.occurrencesPerYear / period.countPerYear
            }
            
            add(cost, prices: prices, code: plan.currencyCode, to: &summary, convert: convert)
        }
    }
    
    func billed(of payments: [Payment], in interval: DateInterval, convert: Conversion) -> CostSummary {
        let recurrence = RecurrenceCalculator(calendar: calendar)
        
        return payments.reduce(into: CostSummary()) { summary, payment in
            let dates = recurrence.dueDates(for: payment, from: interval.start, until: interval.end)
            summary = summary.adding(billed(of: payment, on: dates, convert: convert))
        }
    }
    
    func billed(of payment: Payment, on dates: [Date], convert: Conversion) -> CostSummary {
        let prices = dates.map { payment.price(on: $0, calendar: calendar) }
        var summary = CostSummary()
        
        add(
            sum(of: prices, code: payment.currencyCode, convert: convert),
            prices: prices,
            code: payment.currencyCode,
            to: &summary,
            convert: convert
        )
        
        return summary
    }
    
    func cost(
        of payment: Payment,
        mode: CostMode,
        period: CostPeriod,
        today: Date,
        convert: Conversion
    ) -> Decimal? {
        let prices = prices(of: payment, mode: mode, period: period, today: today)
        
        return sum(of: prices, code: payment.currencyCode, convert: convert).map { sum in
            mode == .timeAdjusted ? sum * payment.cycle.occurrencesPerYear / period.countPerYear : sum
        }
    }
    
    private func sum(of prices: [Decimal?], code: String, convert: Conversion) -> Decimal? {
        let known = prices.compactMap(\.self)
        guard convert(0, code) != nil, prices.isEmpty || !known.isEmpty else { return nil }
        
        return known.reduce(0) { $0 + (convert($1, code) ?? 0) }
    }
    
    private func add(
        _ cost: Decimal?,
        prices: [Decimal?],
        code: String,
        to summary: inout CostSummary,
        convert: Conversion
    ) {
        summary.amount += cost ?? 0
        summary.unpricedCount += prices.contains(nil) ? 1 : 0
        summary.excludedCount += convert(0, code) == nil && prices.contains { $0 != nil } ? 1 : 0
    }
    
    private func prices(of payment: Payment, mode: CostMode, period: CostPeriod, today: Date) -> [Decimal?] {
        switch mode {
        case .timeAdjusted:
            let nextDate = RecurrenceCalculator(calendar: calendar).nextDueDate(for: payment, from: today)
            return nextDate == nil ? [] : [payment.amount]
        case .stillToPay, .billedSoFar:
            return dueDates(of: payment, mode: mode, period: period, today: today).map { payment.price(on: $0, calendar: calendar) }
        }
    }
    
    private func dueDates(of payment: Payment, mode: CostMode, period: CostPeriod, today: Date) -> [Date] {
        guard let interval = calendar.dateInterval(of: period.component, for: today) else { return [] }
        
        let settled = payment.settledEnd(today: today, calendar: calendar)
        let start = mode == .stillToPay ? settled : interval.start
        let end = mode == .stillToPay ? interval.end : settled
        
        return RecurrenceCalculator(calendar: calendar).dueDates(for: payment, from: start, until: end)
    }
}
