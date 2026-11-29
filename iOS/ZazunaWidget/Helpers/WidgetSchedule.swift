//
//  WidgetSchedule.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct WidgetSchedule {
    var calendar = Calendar.zazuna
    var spends: SpendMonth?
    
    var upcoming: [PaymentDue] {
        dues.filter(isOpen)
    }
    
    var monthProgress: MonthProgress {
        let month = day(of: today).prefix(7)
        let monthDues = dues.filter { $0.day.hasPrefix(month) }
        let left = monthDues.filter(isOpen)
        
        return MonthProgress(
            left: sum(of: left),
            paidCount: monthDues.count - left.count,
            totalCount: monthDues.count
        )
    }
    
    var spendTotals: SpendTotals {
        let today = day(of: today)
        let month = String(today.prefix(7))
        let regular = sum(of: dues.filter { $0.day.hasPrefix(month) && $0.day <= today })
        let spent = spends?.month == month ? spends : nil
        
        return SpendTotals(
            month: calendar.date(fromDay: "\(month)-01") ?? self.today,
            spent: spent?.amount ?? 0,
            regular: regular.amount,
            slices: spent?.categories ?? []
        )
    }
    
    var week: [CalendarDay] {
        let start = calendar.startOfDay(for: today)
        
        return (0..<7)
            .compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
            .map(calendarDay)
    }
    
    var weeks: [[CalendarDay?]] {
        guard
            let month = calendar.dateInterval(of: .month, for: today),
            let count = calendar.range(of: .day, in: .month, for: today)?.count
        else { return [] }
        
        let weekday = calendar.component(.weekday, from: month.start)
        let offset = (weekday - calendar.firstWeekday + 7) % 7
        
        let days = (0..<count)
            .compactMap { calendar.date(byAdding: .day, value: $0, to: month.start) }
            .map { Optional(calendarDay(for: $0)) }
        let cells = Array(repeating: nil, count: offset) + days
        let padded = cells + Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        
        return stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<$0 + 7]) }
    }
    
    let today: Date
    let baseCode: String
    let dues: [PaymentDue]
    
    init(today: Date, baseCode: String, dues: [PaymentDue], spends: SpendMonth? = nil) {
        self.today = today
        self.baseCode = baseCode
        self.dues = dues
        self.spends = spends
    }
    
    func dues(on date: Date) -> [PaymentDue] {
        dues.filter { $0.day == day(of: date) }
    }
    
    func sum(of dues: [PaymentDue]) -> CostSummary {
        dues.reduce(into: CostSummary()) { summary, due in
            if let amount = due.baseAmount {
                summary.amount += amount
            } else if due.amount != nil {
                summary.excludedCount += 1
            }
        }
    }
    
    private func isOpen(_ due: PaymentDue) -> Bool {
        due.day >= day(of: today) && due.isPaid != true
    }
    
    private func calendarDay(for date: Date) -> CalendarDay {
        CalendarDay(
            date: date,
            number: calendar.component(.day, from: date),
            isToday: calendar.isDate(date, inSameDayAs: today),
            isPast: date < calendar.startOfDay(for: today),
            dues: dues(on: date)
        )
    }
    
    private func day(of date: Date) -> String {
        calendar.dayString(from: date)
    }
}
