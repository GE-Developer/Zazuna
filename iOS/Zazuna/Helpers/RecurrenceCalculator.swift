//
//  RecurrenceCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct RecurrenceCalculator {
    var calendar = Calendar.zazuna
    
    func nextDueDate(for item: some Recurring, from date: Date = AppDependencies.now) -> Date? {
        upcomingDueDates(for: item, from: date, count: 1).first
    }
    
    func remainingDueDates(for item: some Recurring, from date: Date) -> [Date]? {
        guard let end = endDate(of: item) else { return nil }
        return dueDates(for: item, from: date, until: end)
    }
    
    func dueDates(for item: some Recurring, from start: Date, until end: Date) -> [Date] {
        let anchor = calendar.startOfDay(for: item.firstDate)
        let limit = min(end, endDate(of: item) ?? end)
        var index = firstIndex(for: item.cycle, anchor: anchor, from: start)
        var date = dueDate(at: index, for: item.cycle, anchor: anchor)
        var dates: [Date] = []
        
        while date < limit {
            if !item.isPaused(on: date) {
                dates.append(date)
            }
            
            index += 1
            date = dueDate(at: index, for: item.cycle, anchor: anchor)
        }
        
        return dates
    }
    
    func lastDueDate(for item: some Recurring) -> Date? {
        remainingDueDates(for: item, from: item.firstDate)?.last
    }
    
    func latestDueDate(for item: some Recurring, today: Date) -> Date? {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)) else { return nil }
        
        let cycle = item.cycle
        let recent = calendar.date(byAdding: cycle.component, value: -cycle.step * 2, to: tomorrow) ?? item.firstDate
        
        return dueDates(for: item, from: max(recent, item.firstDate), until: tomorrow).last
            ?? dueDates(for: item, from: item.firstDate, until: tomorrow).last
    }
    
    func lastDueDateInFirstYear(for payment: Payment) -> Date {
        var open = payment
        open.lastBillDate = nil
        open.pauses = []
        
        let anchor = calendar.startOfDay(for: payment.firstBillDate)
        let yearLater = calendar.date(byAdding: .year, value: 1, to: anchor) ?? anchor
        return dueDates(for: open, from: anchor, until: yearLater).last ?? anchor
    }
    
    func pauseStart(for payment: Payment, today: Date) -> Date? {
        var open = payment
        open.pauses = []
        
        let day = calendar.startOfDay(for: today)
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        
        return dueDates(for: open, from: day, until: tomorrow).isEmpty ? nil : tomorrow
    }
    
    func upcomingDueDates(for item: some Recurring, from date: Date, count: Int) -> [Date] {
        let anchor = calendar.startOfDay(for: item.firstDate)
        let first = firstIndex(for: item.cycle, anchor: anchor, from: date)
        
        let dates = (first..<first + count).map { dueDate(at: $0, for: item.cycle, anchor: anchor) }
        
        guard let end = endDate(of: item) else { return dates }
        return dates.filter { $0 < end }
    }
    
    private func endDate(of item: some Recurring) -> Date? {
        item.lastDate.flatMap {
            calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0))
        }
    }
    
    private func firstIndex(for cycle: BillingCycle, anchor: Date, from date: Date) -> Int {
        let day = calendar.startOfDay(for: date)
        guard day > anchor else { return 0 }
        
        let passed = calendar
            .dateComponents([cycle.component], from: anchor, to: day)
            .value(for: cycle.component) ?? 0
        var index = passed / cycle.step
        
        while dueDate(at: index, for: cycle, anchor: anchor) < day {
            index += 1
        }
        
        return index
    }
    
    private func dueDate(at index: Int, for cycle: BillingCycle, anchor: Date) -> Date {
        calendar.date(byAdding: cycle.component, value: index * cycle.step, to: anchor) ?? .distantFuture
    }
}
