//
//  IncomeScheduleCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IncomeScheduleCalculator {
    typealias Conversion = TotalsCalculator.Conversion
    
    var calendar = Calendar.zazuna
    
    private var recurrence: RecurrenceCalculator {
        RecurrenceCalculator(calendar: calendar)
    }
    
    private var mover: DueDayMover {
        DueDayMover(calendar: calendar)
    }
    
    private let lookahead = 24
    
    func expected(of plans: [IncomePlan], received: [Spend], today: Date) -> [ExpectedIncome] {
        guard let month = calendar.dateInterval(of: .month, for: today) else { return [] }
        
        let receivedKeys = keys(of: received)
        
        return plans
            .flatMap { plan in
                ([carried(plan, before: month.start, today: today)].compactMap(\.self)
                    + recurrence.dueDates(for: plan, from: month.start, until: month.end))
                    .filter { isOpen(plan, on: $0, received: receivedKeys) }
                    .map { ExpectedIncome(plan: plan, date: $0) }
            }
            .sorted(by: isOrdered)
    }
    
    func nextDate(of plan: IncomePlan, received: [Spend], today: Date) -> Date? {
        guard !plan.isArchived else { return nil }
        
        let receivedKeys = keys(of: received)
        return recurrence
            .upcomingDueDates(for: plan, from: today, count: lookahead)
            .first { !plan.isPaused(on: $0) && isOpen(plan, on: $0, received: receivedKeys) }
    }
    
    func history(of plan: IncomePlan, received: [Spend], today: Date) -> [IncomeHistoryEntry] {
        let own = received.filter { $0.planID == plan.id }
        let receivedDays = Set(own.map { day(of: $0) })
        let start = calendar.startOfDay(for: today)
        
        let receipts = own.map { spend in
            IncomeHistoryEntry(
                date: calendar.date(fromDay: day(of: spend)) ?? spend.day,
                status: isPlanned(spend) ? .received : .receivedOther,
                amount: spend.amount,
                currencyCode: spend.currencyCode,
                spend: spend
            )
        }
        
        let skips = plan.skippedDays
            .filter { !receivedDays.contains($0) }
            .compactMap { calendar.date(fromDay: $0) }
            .map { IncomeHistoryEntry(date: $0, status: .skipped, amount: plan.amount, currencyCode: plan.currencyCode) }
        
        let overdue = expected(of: [plan], received: own, today: today).map(\.date).filter { $0 < start }
        let waiting = (overdue + [nextDate(of: plan, received: own, today: today)].compactMap(\.self))
            .map { IncomeHistoryEntry(date: $0, status: .expected, amount: plan.amount, currencyCode: plan.currencyCode) }
        
        let receivedKeys = keys(of: own)
        let missed = recurrence
            .dueDates(for: plan, from: plan.firstDate, until: start)
            .filter { !overdue.contains($0) && isOpen(plan, on: $0, received: receivedKeys) }
            .map { IncomeHistoryEntry(date: $0, status: .missed, amount: plan.amount, currencyCode: plan.currencyCode) }
        
        return (receipts + skips + waiting + missed).sorted { $0.date > $1.date }
    }
    
    func receipt(for expectation: ExpectedIncome, today: Date) -> Spend {
        let plan = expectation.plan
        
        return Spend(
            id: .receipt(plan: plan.id, day: expectation.day),
            kind: .income,
            amount: plan.amount ?? 0,
            currencyCode: plan.currencyCode,
            day: calendar.startOfDay(for: today),
            categoryID: plan.categoryID,
            note: plan.name,
            planID: plan.id,
            planDay: expectation.day,
            planAmount: plan.amount
        )
    }
    
    func outcome(for expectation: ExpectedIncome, today: Date) -> ReceiveOutcome {
        let receipt = receipt(for: expectation, today: today)
        return expectation.plan.amount == nil ? .needsAmount(receipt) : .ready(receipt)
    }
    
    func rescheduled(_ plan: IncomePlan, received: [Spend]) -> (plan: IncomePlan, moved: [Spend]) {
        var plan = plan
        plan.skippedDays = Set(plan.skippedDays.map { mover.day(nearestTo: $0, in: plan) ?? $0 })
        
        let moved = received
            .filter { $0.planID == plan.id }
            .compactMap { spend -> Spend? in
                guard let planDay = spend.planDay, let day = mover.day(nearestTo: planDay, in: plan), day != planDay else { return nil }
                
                var copy = spend
                copy.planDay = day
                return copy
            }
        
        return (plan, moved)
    }
    
    func summary(of expected: [ExpectedIncome], baseCode: String, convert: Conversion) -> CostSummary {
        expected.reduce(into: CostSummary()) { summary, expectation in
            let plan = expectation.plan
            
            guard let amount = plan.amount else {
                summary.unpricedCount += 1
                return
            }
            
            if let converted = plan.currencyCode == baseCode ? amount : convert(amount, plan.currencyCode) {
                summary.amount += converted
            } else {
                summary.excludedCount += 1
            }
        }
    }
    
    private func carried(_ plan: IncomePlan, before start: Date, today: Date) -> Date? {
        guard
            let last = lastOpenDate(of: plan, before: start),
            let dayAfter = calendar.date(byAdding: .day, value: 1, to: last)
        else { return nil }
        
        let next = recurrence
            .upcomingDueDates(for: plan, from: dayAfter, count: lookahead)
            .first { !plan.isPaused(on: $0) }
        
        return next.map { calendar.startOfDay(for: today) < $0 } ?? true ? last : nil
    }
    
    private func lastOpenDate(of plan: IncomePlan, before start: Date) -> Date? {
        let recent = recurrence.dueDates(for: plan, from: cycleBefore(start, of: plan), until: start).last
        guard recent == nil, let paused = plan.pauses.map(\.start).min(), paused < start else { return recent }
        
        return recurrence.dueDates(for: plan, from: cycleBefore(paused, of: plan), until: start).last
    }
    
    private func cycleBefore(_ date: Date, of plan: IncomePlan) -> Date {
        calendar.date(byAdding: plan.cycle.component, value: -plan.cycle.step, to: date) ?? date
    }
    
    private func keys(of received: [Spend]) -> Set<String> {
        Set(received.compactMap { spend in spend.planID.map { "\($0.uuidString)|\(day(of: spend))" } })
    }
    
    private func isOpen(_ plan: IncomePlan, on date: Date, received: Set<String>) -> Bool {
        let day = calendar.dayString(from: date)
        return !plan.skippedDays.contains(day) && !received.contains("\(plan.id.uuidString)|\(day)")
    }
    
    private func day(of spend: Spend) -> String {
        spend.planDay ?? calendar.dayString(from: spend.day)
    }
    
    private func isPlanned(_ spend: Spend) -> Bool {
        spend.planAmount.map { spend.amount == $0 } ?? true
    }
    
    private func isOrdered(_ first: ExpectedIncome, _ second: ExpectedIncome) -> Bool {
        guard first.date == second.date else { return first.date < second.date }
        guard first.plan.sortOrder == second.plan.sortOrder else { return first.plan.sortOrder < second.plan.sortOrder }
        return first.plan.createdAt < second.plan.createdAt
    }
}
