//
//  BalanceCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct BalanceCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    private struct Moment: Comparable {
        let day: String
        let time: Date
        
        static func < (lhs: Moment, rhs: Moment) -> Bool {
            (lhs.day, lhs.time) < (rhs.day, rhs.time)
        }
    }
    
    private struct Flow {
        let moment: Moment
        let amount: Decimal?
        let source: UUID
    }
    
    var calendar = Calendar.zazuna
    
    private let spending = SpendCalculator()
    private let shiftGap: TimeInterval = 1
    
    func ordered(_ records: [BalanceRecord]) -> [BalanceRecord] {
        records.sorted { BalanceRecord.isOrdered($0, $1) }
    }
    
    func effectiveDay(of income: Spend) -> String {
        let day = calendar.dayString(from: income.day)
        guard let planDay = income.planDay ?? income.keptPlanDay else { return day }
        return min(planDay, day)
    }
    
    func summary(
        records: [BalanceRecord],
        shifts: [BalanceRecord] = [],
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> BalanceSummary? {
        guard let base = ordered(records).last else { return nil }
        
        let counted = counted(after: base, payments: payments, spends: spends, incomes: incomes, shifts: shifts, today: today, baseCode: baseCode, convert: convert)
        let anchor = converted(base.amount, code: base.currencyCode, baseCode: baseCode, convert: convert)
        let sum = total(of: counted)
        
        return BalanceSummary(
            amount: anchor.map { $0 + sum.amount },
            excludedCount: sum.excludedCount + (anchor == nil ? 1 : 0)
        )
    }
    
    func movement(
        records: [BalanceRecord],
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> BalanceMovement? {
        guard let base = ordered(records).last else { return nil }
        
        let spent = counted(after: base, payments: payments, spends: spends, incomes: [], shifts: [], today: today, baseCode: baseCode, convert: convert)
        let received = counted(after: base, payments: [], spends: [], incomes: incomes, shifts: [], today: today, baseCode: baseCode, convert: convert)
        return BalanceMovement(spent: -total(of: spent).amount, received: total(of: received).amount)
    }
    
    func steps(
        records: [BalanceRecord],
        shifts: [BalanceRecord] = [],
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        baseCode: String,
        convert: Conversion
    ) -> [BalanceStep] {
        let history = ordered(records)
        guard let first = history.first, let last = history.last else { return [] }
        
        let moments = history.map { moment(of: $0) }
        let lastDay = calendar.dayString(from: last.day)
        var totals = Array(repeating: Decimal(0), count: history.count)
        var missing = Array(repeating: Set<UUID>(), count: history.count)
        
        if history.count > 1 {
            let inner = flows(payments: payments, spends: spends, incomes: incomes, shifts: shifts, from: first.day, through: last.day, baseCode: baseCode, convert: convert)
            
            for flow in inner where flow.moment.day <= lastDay {
                let index = segment(of: flow.moment, in: moments)
                guard index >= 1, index < history.count else { continue }
                
                if let amount = flow.amount {
                    totals[index] += amount
                } else {
                    missing[index].insert(flow.source)
                }
            }
        }
        
        let anchors = history.map { converted($0.amount, code: $0.currencyCode, baseCode: baseCode, convert: convert) }
        
        return history.indices.map { index in
            guard index > 0 else {
                return BalanceStep(record: history[index], isStart: true, difference: nil, excludedCount: 0)
            }
            
            let difference = anchors[index].flatMap { entered in
                anchors[index - 1].map { previous in entered - (previous + totals[index]) }
            }
            
            return BalanceStep(record: history[index], isStart: false, difference: difference, excludedCount: missing[index].count)
        }
    }
    
    func changes(
        records: [BalanceRecord],
        spends: [Spend],
        incomes: [Spend],
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> [WidgetBalance.Change] {
        guard let base = ordered(records).last else { return [] }
        
        let start = moment(of: base)
        let last = calendar.dayString(from: today)
        let future = flows(payments: [], spends: spends, incomes: incomes, shifts: [], from: base.day, through: today, baseCode: baseCode, convert: convert)
            .filter { $0.moment > start && $0.moment.day > last }
        
        return Dictionary(grouping: future) { $0.moment.day }
            .map { day, flows in
                let sum = total(of: flows)
                return WidgetBalance.Change(day: day, amount: sum.amount, excludedCount: sum.excludedCount)
            }
            .sorted { $0.day < $1.day }
    }
    
    func shifts(
        of item: UUID,
        records: [BalanceRecord],
        removed: BalanceItems,
        added: BalanceItems = BalanceItems(),
        now: Date,
        baseCode: String,
        convert: Conversion
    ) -> [BalanceShift] {
        let history = ordered(records)
        guard let first = history.first, let last = history.last else { return [] }
        
        let moments = history.map { moment(of: $0) }
        let today = calendar.dayString(from: now)
        let through = max(now, last.day)
        let gone = flows(payments: removed.payments, spends: removed.spends, incomes: removed.incomes, shifts: [], from: first.day, through: through, baseCode: baseCode, convert: convert)
        let opened = flows(payments: added.payments, spends: added.spends, incomes: added.incomes, shifts: [], from: first.day, through: through, baseCode: baseCode, convert: convert)
        let before = totals(of: gone, in: moments, today: today)
        let after = totals(of: opened, in: moments, today: today)
        
        return history.indices.compactMap { index in
            let amount = before[index + 1] - after[index + 1]
            guard amount != 0 else { return nil }
            
            let anchor = history[index]
            let record = BalanceRecord(
                id: .shift(of: item, after: anchor.id),
                amount: amount,
                currencyCode: baseCode,
                day: anchor.day,
                createdAt: anchor.createdAt.addingTimeInterval(shiftGap)
            )
            return BalanceShift(item: item, record: record)
        }
    }
    
    // MARK: - Flows
    
    private func counted(
        after base: BalanceRecord,
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        shifts: [BalanceRecord],
        today: Date,
        baseCode: String,
        convert: Conversion
    ) -> [Flow] {
        let start = moment(of: base)
        let last = calendar.dayString(from: today)
        return flows(payments: payments, spends: spends, incomes: incomes, shifts: shifts, from: base.day, through: today, baseCode: baseCode, convert: convert)
            .filter { $0.moment > start && $0.moment.day <= last }
    }
    
    private func flows(
        payments: [Payment],
        spends: [Spend],
        incomes: [Spend],
        shifts: [BalanceRecord],
        from start: Date,
        through end: Date,
        baseCode: String,
        convert: Conversion
    ) -> [Flow] {
        let first = calendar.dayString(from: start)
        var result: [Flow] = []
        
        for spend in spends where spend.importDay == nil {
            let day = calendar.dayString(from: spend.day)
            guard day >= first else { continue }
            
            let amount = spending.baseAmount(of: spend, baseCode: baseCode, convert: convert)
            result.append(Flow(moment: Moment(day: day, time: spend.createdAt), amount: amount.map { -$0 }, source: spend.id))
        }
        
        for income in incomes where income.importDay == nil {
            let day = effectiveDay(of: income)
            guard day >= first else { continue }
            
            let amount = spending.baseAmount(of: income, baseCode: baseCode, convert: convert)
            result.append(Flow(moment: Moment(day: day, time: income.createdAt), amount: amount, source: income.id))
        }
        
        for shift in shifts {
            let amount = converted(shift.amount, code: shift.currencyCode, baseCode: baseCode, convert: convert)
            result.append(Flow(moment: moment(of: shift), amount: amount, source: shift.id))
        }
        
        guard let until = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: end)) else { return result }
        
        let from = calendar.startOfDay(for: start)
        let recurrence = RecurrenceCalculator(calendar: calendar)
        
        for payment in payments {
            for date in recurrence.dueDates(for: payment, from: from, until: until) {
                let day = calendar.dayString(from: date)
                if let importDay = payment.importDay, day <= importDay { continue }
                
                let planned = payment.plannedPrice(on: date)
                
                if let planned {
                    let amount = converted(planned, code: payment.currencyCode, baseCode: baseCode, convert: convert)
                    result.append(Flow(moment: Moment(day: day, time: .distantPast), amount: amount.map { -$0 }, source: payment.id))
                }
                
                if let paid = payment.paidAmounts[day], paid != (planned ?? 0) {
                    let amount = converted((planned ?? 0) - paid, code: payment.currencyCode, baseCode: baseCode, convert: convert)
                    let time = payment.markedAt[day] ?? .distantPast
                    result.append(Flow(moment: Moment(day: day, time: time), amount: amount, source: payment.id))
                }
            }
        }
        
        return result
    }
    
    private func moment(of record: BalanceRecord) -> Moment {
        Moment(day: calendar.dayString(from: record.day), time: record.createdAt)
    }
    
    private func converted(_ amount: Decimal, code: String, baseCode: String, convert: Conversion) -> Decimal? {
        code == baseCode ? amount : convert(amount, code)
    }
    
    private func total(of flows: [Flow]) -> CostSummary {
        CostSummary(
            amount: flows.reduce(Decimal(0)) { $0 + ($1.amount ?? 0) },
            excludedCount: Set(flows.filter { $0.amount == nil }.map { $0.source }).count
        )
    }
    
    private func totals(of flows: [Flow], in moments: [Moment], today: String) -> [Decimal] {
        var totals = Array(repeating: Decimal(0), count: moments.count + 1)
        
        for flow in flows {
            let index = segment(of: flow.moment, in: moments)
            guard index >= 1, index < moments.count || flow.moment.day <= today, let amount = flow.amount else { continue }
            totals[index] += amount
        }
        
        return totals
    }
    
    private func segment(of moment: Moment, in moments: [Moment]) -> Int {
        var low = 0
        var high = moments.count
        
        while low < high {
            let middle = (low + high) / 2
            
            if moments[middle] < moment {
                low = middle + 1
            } else {
                high = middle
            }
        }
        
        return low
    }
}
