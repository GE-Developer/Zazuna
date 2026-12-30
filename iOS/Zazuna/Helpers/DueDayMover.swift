//
//  DueDayMover.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DueDayMover {
    var calendar = Calendar.zazuna
    
    private var recurrence: RecurrenceCalculator {
        RecurrenceCalculator(calendar: calendar)
    }
    
    func day<Item: Recurring & Pausable>(nearestTo day: String, in item: Item, notAfter today: Date? = nil) -> String? {
        guard let date = calendar.date(fromDay: day) else { return nil }
        
        var open = item
        open.pauses = []
        
        let cycle = item.cycle
        let start = calendar.date(byAdding: cycle.component, value: -cycle.step, to: date) ?? date
        let limit = calendar.date(byAdding: cycle.component, value: cycle.step, to: date) ?? date
        let end = calendar.date(byAdding: .day, value: 1, to: date) ?? date
        let before = recurrence.dueDates(for: open, from: start, until: end).last
        let after = recurrence.nextDueDate(for: open, from: date).flatMap { $0 < limit ? $0 : nil }
        let nearest = [before, after].compactMap(\.self).min { distance($0, date) < distance($1, date) }
        
        if let today, let nearest, date <= today, today < nearest {
            return day
        }
        
        return nearest.map { calendar.dayString(from: $0) }
    }
    
    func moved<Item: Recurring & Pausable, Value>(_ values: [String: Value], in item: Item, notAfter today: Date? = nil) -> [String: Value] {
        let candidates = values.map { key, value in
            let day = self.day(nearestTo: key, in: item, notAfter: today) ?? key
            return (key: key, day: day, distance: distance(from: key, to: day), value: value)
        }
        
        return candidates
            .sorted { ($0.distance, $0.key) < ($1.distance, $1.key) }
            .reduce(into: [:]) { result, candidate in
                let day = result[candidate.day] == nil ? candidate.day : candidate.key
                
                if result[day] == nil {
                    result[day] = candidate.value
                }
            }
    }
    
    private func distance(from first: String, to second: String) -> TimeInterval {
        guard let start = calendar.date(fromDay: first), let end = calendar.date(fromDay: second) else { return .infinity }
        return distance(start, end)
    }
    
    private func distance(_ first: Date, _ second: Date) -> TimeInterval {
        abs(first.timeIntervalSince(second))
    }
}
