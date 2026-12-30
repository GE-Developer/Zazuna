//
//  UsualSpending.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct UsualSpending: Equatable, Sendable {
    typealias Span = (from: Date, to: Date)
    
    var onlyMonth: Date? {
        months.count == 1 ? months.first : nil
    }
    
    let months: [Date]
    let amount: Decimal
    
    static let monthCount = 3
    
    init?(before month: Date, history: [(start: Date, outgoing: Decimal)], calendar: Calendar = .zazuna) {
        let months = Self.months(of: month, in: history, calendar: calendar)
        guard !months.isEmpty else { return nil }
        
        self.months = months
        amount = history.filter { months.contains($0.start) }.map(\.outgoing).average
    }
    
    static func months(of month: Date, in history: [(start: Date, outgoing: Decimal)], calendar: Calendar = .zazuna) -> [Date] {
        let number = calendar.monthNumber(of: month)
        return history
            .filter { (1...monthCount).contains(number - calendar.monthNumber(of: $0.start)) && $0.outgoing > 0 }
            .map(\.start)
    }
    
    static func spans(from start: Date, to stop: Date, calendar: Calendar = .zazuna) -> [Span] {
        let month = calendar.monthStart(of: start)
        let first = calendar.component(.day, from: start)
        let last = calendar.component(.day, from: stop)
        let isWhole = last == length(of: month, calendar: calendar)
        
        return (1...monthCount).reversed().compactMap { offset in
            guard let earlier = calendar.date(byAdding: .month, value: -offset, to: month) else { return nil }
            
            let length = length(of: earlier, calendar: calendar)
            return span(from: min(first, length), to: isWhole ? length : min(last, length), in: earlier, calendar: calendar)
        }
    }
    
    private static func span(from first: Int, to last: Int, in month: Date, calendar: Calendar) -> Span? {
        guard
            let from = calendar.date(byAdding: .day, value: first - 1, to: month),
            let to = calendar.date(byAdding: .day, value: last - 1, to: month)
        else { return nil }
        return (from: from, to: to)
    }
    
    private static func length(of month: Date, calendar: Calendar) -> Int {
        calendar.range(of: .day, in: .month, for: month)?.count ?? 0
    }
}
