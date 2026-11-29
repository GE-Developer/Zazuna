//
//  RelativeDay.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum RelativeDay: Hashable {
    case ahead(DuePeriod)
    case yesterday
    case daysAgo(Int)
    
    @MainActor
    var title: String {
        switch self {
        case .ahead(let period): period.shortTitle
        case .yesterday: L10n("Spends.yesterday")
        case .daysAgo(let count): L10n("\(count) Income.daysAgo")
        }
    }
    
    init(from today: Date, to date: Date, calendar: Calendar = .zazuna) {
        let start = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
        
        self = switch days {
        case ..<(-1): .daysAgo(-days)
        case -1: .yesterday
        default: .ahead(DuePeriod(from: today, to: date, calendar: calendar))
        }
    }
}
