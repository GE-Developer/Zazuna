//
//  CashflowCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct CashflowCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    var calendar = Calendar.zazuna
    
    private var balance: MonthBalanceCalculator {
        MonthBalanceCalculator(calendar: calendar)
    }
    
    private var totals: TotalsCalculator {
        TotalsCalculator(calendar: calendar)
    }
    
    private var recurrence: RecurrenceCalculator {
        RecurrenceCalculator(calendar: calendar)
    }
    
    private let spendCalculator = SpendCalculator()
    private let monthMiddle: TimeInterval = 14 * 86_400
    
    func months(
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        moves: [GoalMove] = [],
        categories: [PaymentCategory],
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> [FlowMonth] {
        guard let firstDay = start(payments: payments, records: spends + incomes) else { return [] }
        
        let first = number(of: firstDay)
        let current = number(of: today)
        guard first <= current else { return [] }
        
        var months = (first...current).map { FlowMonth(start: start(ofMonth: $0)) }
        let history = DateInterval(start: start(ofMonth: first), end: start(ofMonth: current + 1))
        
        if let billable = balance.billable(history, today: today) {
            add(payments, in: billable, categories: categories, convert: convert, to: &months)
        }
        
        add(spends, kind: .spending, first: first, categories: categories, baseCode: baseCode, convert: convert, to: &months)
        add(incomes, kind: .income, first: first, categories: categories, baseCode: baseCode, convert: convert, to: &months)
        
        let setAside = GoalCalculator(calendar: calendar).setAside(
            moves,
            incomes: Dictionary(incomes.map { ($0.id, $0) }) { first, _ in first },
            baseCode: baseCode,
            convert: convert
        )
        return months.map { month in
            var month = month
            month.setAside = setAside[month.start] ?? 0
            return month
        }
    }
    
    func start(payments: [Payment], records: [Spend]) -> Date? {
        let first = (payments.map(\.firstBillDate) + records.map(\.day)).min()
        return first.map { calendar.monthStart(of: $0) }
    }
    
    // MARK: - Spans
    
    func span(of range: CashflowRange, custom: MonthSpan, page: Int, current: Int) -> MonthSpan {
        let base = range.months.map { MonthSpan(first: current - $0 + 1, last: current) } ?? custom
        let shifted = base.shifted(by: -page * base.count)
        return shifted.last > current ? shifted.shifted(by: current - shifted.last) : shifted
    }
    
    func freeSpan(current: Int) -> MonthSpan {
        MonthSpan(first: current - PremiumRules.freeTrendMonths + 1, last: current)
    }
    
    func lockedSpan(of span: MonthSpan, current: Int, isPremium: Bool) -> MonthSpan? {
        let free = freeSpan(current: current)
        guard !isPremium, span.first < free.first else { return nil }
        return MonthSpan(first: span.first, last: min(span.last, free.first - 1))
    }
    
    func isLocked(_ span: MonthSpan, current: Int, isPremium: Bool) -> Bool {
        lockedSpan(of: span, current: current, isPremium: isPremium) == span
    }
    
    func months(in span: MonthSpan, of history: [FlowMonth]) -> [FlowMonth] {
        let byNumber = Dictionary(history.map { (number(of: $0.start.addingTimeInterval(monthMiddle)), $0) }) { first, _ in first }
        
        return span.numbers.map { number in
            var month = byNumber[number] ?? FlowMonth(start: start(ofMonth: number))
            month.start = start(ofMonth: number)
            return month
        }
    }
    
    func total(of months: ArraySlice<FlowMonth>, _ value: (FlowMonth) -> Decimal) -> Decimal {
        months.reduce(0) { $0 + value($1) }
    }
    
    func omitted(in months: ArraySlice<FlowMonth>) -> CostSummary {
        CostSummary(excludedCount: months.reduce(into: Set<UUID>()) { $0.formUnion($1.excluded) }.count)
    }
    
    // MARK: - Month numbers
    
    func number(of date: Date) -> Int {
        calendar.monthNumber(of: date)
    }
    
    func start(ofMonth number: Int) -> Date {
        calendar.date(from: DateComponents(year: number / 12, month: number % 12 + 1, day: 1)) ?? .distantPast
    }
    
    // MARK: - Filling months
    
    private func key(of payment: Payment, in categories: [PaymentCategory]) -> FlowKey {
        let kind = CategoryKind(payment.kind)
        return FlowKey(kind: kind, categoryID: categories.category(id: payment.categoryID, kind: kind)?.id)
    }
    
    private func add(
        _ payments: [Payment],
        in interval: DateInterval,
        categories: [PaymentCategory],
        convert: Conversion,
        to months: inout [FlowMonth]
    ) {
        let recurrence = self.recurrence
        let totals = self.totals
        let starts = months.map(\.start)
        
        for payment in payments {
            let key = key(of: payment, in: categories)
            let dates = recurrence.dueDates(for: payment, from: interval.start, until: interval.end)
            
            for (index, dates) in grouped(dates, by: starts) {
                let billed = totals.billed(of: payment, on: dates, convert: convert)
                months[index].outgoing = months[index].outgoing.adding(billed)
                add(billed, id: payment.id, key: key, to: &months[index])
            }
        }
    }
    
    private func grouped(_ dates: [Date], by starts: [Date]) -> [Int: [Date]] {
        var index = 0
        var groups: [Int: [Date]] = [:]
        
        for date in dates {
            while index + 1 < starts.count, date >= starts[index + 1] {
                index += 1
            }
            
            groups[index, default: []].append(date)
        }
        
        return groups
    }
    
    private func add(_ summary: CostSummary, id: UUID, key: FlowKey, to month: inout FlowMonth) {
        if summary.amount != 0 {
            month.amounts[key, default: 0] += summary.amount
        }
        
        if summary.excludedCount > 0 {
            month.excluded.insert(id)
        }
    }
    
    private func add(
        _ records: [Spend],
        kind: CategoryKind,
        first: Int,
        categories: [PaymentCategory],
        baseCode: String,
        convert: Conversion,
        to months: inout [FlowMonth]
    ) {
        for record in records {
            let index = number(of: record.day) - first
            guard months.indices.contains(index) else { continue }
            
            let amount = spendCalculator.baseAmount(of: record, baseCode: baseCode, convert: convert)
            let key = FlowKey(kind: kind, categoryID: categories.category(id: record.categoryID, kind: kind)?.id)
            let summary = amount.map { CostSummary(amount: $0) } ?? CostSummary(excludedCount: 1)
            
            if kind == .income {
                months[index].income = months[index].income.adding(summary)
            } else {
                months[index].outgoing = months[index].outgoing.adding(summary)
            }
            
            add(summary, id: record.id, key: key, to: &months[index])
        }
    }
}
