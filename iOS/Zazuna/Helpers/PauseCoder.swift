//
//  PauseCoder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct PauseCoder {
    var calendar = Calendar.zazuna
    
    func text(from pauses: [PausePeriod]) -> String {
        pauses
            .map { "\(calendar.dayString(from: $0.start))/\($0.end.map(calendar.dayString) ?? "")" }
            .joined(separator: ";")
    }
    
    func pauses(from text: String) -> [PausePeriod] {
        text.split(separator: ";").compactMap { period in
            let days = period.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
            guard days.count == 2, let start = calendar.date(fromDay: days[0]) else { return nil }
            return PausePeriod(start: start, end: calendar.date(fromDay: days[1]))
        }
    }
}
