//
//  OutlookCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OutlookCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    private struct Step {
        let date: Date
        let low: Decimal
        let end: Decimal
    }
    
    var calendar = Calendar.zazuna
    
    private var recurrence: RecurrenceCalculator {
        RecurrenceCalculator(calendar: calendar)
    }
    
    private var schedule: IncomeScheduleCalculator {
        IncomeScheduleCalculator(calendar: calendar)
    }
    
    private let spending = SpendCalculator()
    private let dayLimit = 366
    private let paydayDays = 45
    private let shortMonthDays = 7
    private let paceDays = 90
    private let minPaceDays = 14
    private let minMedianCount = 10
    private let largeTimes: Decimal = 10
    
    func outlook(
        balance: Decimal?,
        correctedOn: Date?,
        payments: [Payment],
        plans: [IncomePlan],
        received: [Spend],
        journal: [Spend],
        today: Date,
        until date: Date? = nil,
        amount: Decimal? = nil,
        baseCode: String,
        convert: Conversion
    ) -> Outlook {
        let start = calendar.startOfDay(for: today)
        let tomorrow = day(1, after: start)
        let end = min(end(of: date, plans: plans, received: received, from: start), day(dayLimit + 1, after: start))
        let dates = Array((1...dayLimit).map { day($0, after: start) }.prefix { $0 < end })
        let charges = charges(of: payments, from: tomorrow, until: end, convert: convert)
        let incomes = incomes(of: plans, received: received, from: tomorrow, until: end, convert: convert)
        let corrected = correctedOn.map { calendar.startOfDay(for: $0) } ?? .distantPast
        let unmarked = schedule.expected(of: plans, received: received, today: start)
            .filter { $0.date >= corrected && $0.date < tomorrow }
            .map { flow(of: $0, convert: convert) }
        let pace = pace(of: journal, until: tomorrow, baseCode: baseCode, convert: convert)
        
        return Outlook(
            until: dates.last ?? start,
            days: dates.count,
            payments: charges,
            incomes: incomes,
            unmarked: unmarked,
            pace: pace,
            forecast: balance.map { balance in
                forecast(
                    from: balance,
                    on: start,
                    over: dates,
                    charges: charges,
                    incomes: incomes,
                    unmarked: summary(of: unmarked).amount,
                    perDay: pace?.perDay,
                    amount: amount
                )
            }
        )
    }
    
    func charges(of payments: [Payment], from start: Date, until end: Date, convert: Conversion) -> [Outlook.Flow] {
        payments
            .flatMap { payment in
                recurrence.dueDates(for: payment, from: start, until: end).map { date in
                    let price = payment.price(on: date, calendar: calendar)
                    return Outlook.Flow(
                        itemID: payment.id,
                        name: payment.name,
                        date: date,
                        amount: price,
                        currencyCode: payment.currencyCode,
                        baseAmount: price.flatMap { convert($0, payment.currencyCode) }
                    )
                }
            }
            .sorted { ($0.date, $0.name) < ($1.date, $1.name) }
    }
    
    func incomes(of plans: [IncomePlan], received: [Spend], from start: Date, until end: Date, convert: Conversion) -> [Outlook.Flow] {
        schedule.expected(of: plans, received: received, from: start, until: end).map { flow(of: $0, convert: convert) }
    }
    
    func summary(of flows: [Outlook.Flow]) -> CostSummary {
        flows.reduce(into: CostSummary()) { summary, flow in
            guard flow.amount != nil else { return }
            summary.add(converted: flow.baseAmount)
        }
    }
    
    // MARK: - Period
    
    private func end(of date: Date?, plans: [IncomePlan], received: [Spend], from start: Date) -> Date {
        if let date, calendar.startOfDay(for: date) > start {
            return day(1, after: calendar.startOfDay(for: date))
        }
        
        let payday = schedule.expected(of: plans, received: received, from: day(1, after: start), until: day(paydayDays + 1, after: start)).first
        if let payday {
            return max(payday.date, day(2, after: start))
        }
        
        let month = monthEnd(of: start)
        return day(shortMonthDays, after: start) < month ? month : monthEnd(of: month)
    }
    
    private func monthEnd(of date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.end ?? date
    }
    
    private func day(_ offset: Int, after start: Date) -> Date {
        calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: start) ?? start)
    }
    
    // MARK: - Flows
    
    private func flow(of expectation: ExpectedIncome, convert: Conversion) -> Outlook.Flow {
        let plan = expectation.plan
        return Outlook.Flow(
            itemID: plan.id,
            name: plan.name,
            date: expectation.date,
            amount: plan.amount,
            currencyCode: plan.currencyCode,
            baseAmount: plan.amount.flatMap { convert($0, plan.currencyCode) }
        )
    }
    
    // MARK: - Usual pace
    
    private func pace(of journal: [Spend], until tomorrow: Date, baseCode: String, convert: Conversion) -> Outlook.Pace? {
        let past = journal.filter { $0.day < tomorrow }
        guard let first = past.map(\.day).min() else { return nil }
        
        let days = (1...paceDays).first { day(-$0, after: tomorrow) <= first } ?? paceDays
        guard days >= minPaceDays else { return nil }
        
        let earliest = day(-days, after: tomorrow)
        let recent = past.filter { $0.day >= earliest }
        let known = recent.compactMap { spend in
            spending.baseAmount(of: spend, baseCode: baseCode, convert: convert).map { (spend: spend, amount: $0) }
        }
        guard !known.isEmpty else { return nil }
        
        let ceiling = known.count < minMedianCount ? nil : median(of: known.map(\.amount)) * largeTimes
        let large = known.filter { item in ceiling.map { item.amount > $0 } ?? false }
        let total = known.reduce(0) { $0 + $1.amount } - large.reduce(0) { $0 + $1.amount }
        
        return Outlook.Pace(
            perDay: total / Decimal(days),
            excludedCount: recent.count - known.count,
            large: large.map(\.spend)
        )
    }
    
    private func median(of amounts: [Decimal]) -> Decimal {
        let sorted = amounts.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
    
    // MARK: - Forecast
    
    private func forecast(
        from balance: Decimal,
        on start: Date,
        over dates: [Date],
        charges: [Outlook.Flow],
        incomes: [Outlook.Flow],
        unmarked: Decimal,
        perDay: Decimal?,
        amount: Decimal?
    ) -> Outlook.Forecast {
        let leaving = totals(of: charges)
        let coming = totals(of: incomes)
        let plainSteps = steps(from: balance, over: dates, leaving: leaving, coming: coming)
        let plain = path(of: plainSteps, from: balance, on: start)
        let usual = perDay.map { path(of: steps(from: balance, over: dates, leaving: leaving, coming: coming, perDay: $0), from: balance, on: start) }
        let free = plainSteps.enumerated().map { $0.element.low / Decimal($0.offset + 1) }.min() ?? 0
        let secured = path(of: steps(from: balance, over: dates, leaving: leaving, coming: [:], perDay: perDay ?? 0), from: balance, on: start)
        
        return Outlook.Forecast(
            plain: plain,
            usual: usual,
            freePerDay: max(free, 0),
            verdict: verdict(on: amount ?? 0, lowest: (usual ?? plain).lowest, secured: secured.lowest, unmarked: unmarked)
        )
    }
    
    private func verdict(on amount: Decimal, lowest: Decimal, secured: Decimal, unmarked: Decimal) -> Outlook.Verdict {
        let rest = lowest - amount
        let fitsLater: OutlookFit = rest + unmarked >= 0 ? .onlyWithIncome : .no
        return Outlook.Verdict(lowest: rest, shortBy: rest < 0 ? -rest : nil, fit: secured >= amount ? .yes : fitsLater)
    }
    
    private func totals(of flows: [Outlook.Flow]) -> [String: Decimal] {
        flows.reduce(into: [:]) { $0[calendar.dayString(from: $1.date), default: 0] += $1.baseAmount ?? 0 }
    }
    
    private func steps(
        from balance: Decimal,
        over dates: [Date],
        leaving: [String: Decimal],
        coming: [String: Decimal],
        perDay: Decimal = 0
    ) -> [Step] {
        var current = balance
        
        return dates.map { date in
            let day = calendar.dayString(from: date)
            let low = current - (leaving[day] ?? 0) - perDay
            current = low + (coming[day] ?? 0)
            return Step(date: date, low: low, end: current)
        }
    }
    
    private func path(of steps: [Step], from balance: Decimal, on start: Date) -> Outlook.Path {
        let lowest = steps.min { $0.low < $1.low }.flatMap { $0.low < balance ? $0 : nil }
        return Outlook.Path(lowest: lowest?.low ?? balance, lowestDay: lowest?.date ?? start, end: steps.last?.end ?? balance)
    }
}
