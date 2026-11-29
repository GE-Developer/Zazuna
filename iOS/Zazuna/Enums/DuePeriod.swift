//
//  DuePeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum DuePeriod: Hashable {
    case today
    case tomorrow
    case days(Int)
    case weeks(Int)
    case nextMonth
    case months(Int)
    
    @MainActor
    var shortTitle: String {
        switch self {
        case .today: L10n("Due.today")
        case .tomorrow: L10n("Due.tomorrow")
        case .days(let count): L10n("\(count) Due.days")
        case .weeks(let count): L10n("\(count) Due.weeks")
        case .nextMonth: L10n("Due.nextMonth")
        case .months(let count): L10n("\(count) Due.months")
        }
    }
    
    @MainActor
    var compactTitle: String {
        switch self {
        case .today: L10n("Due.today")
        case .tomorrow: L10n("Due.tomorrow")
        case .days(let count): L10n("\(count) Due.Short.days")
        case .weeks(let count): L10n("\(count) Due.Short.weeks")
        case .nextMonth: L10n("Due.Short.nextMonth")
        case .months(let count): L10n("\(count) Due.Short.months")
        }
    }
    
    @MainActor
    var longTitle: String {
        switch self {
        case .today: L10n("Due.Long.today")
        case .tomorrow: L10n("Due.Long.tomorrow")
        case .days(let count): L10n("\(count) Due.Long.days")
        case .weeks(let count): L10n("\(count) Due.Long.weeks")
        case .nextMonth: L10n("Due.Long.nextMonth")
        case .months(let count): L10n("\(count) Due.Long.months")
        }
    }
    
    init(from today: Date, to dueDate: Date, calendar: Calendar = .zazuna) {
        let start = calendar.startOfDay(for: today)
        let days = calendar.dateComponents([.day], from: start, to: dueDate).day ?? 0
        let parts = calendar.dateComponents([.month, .day], from: start, to: dueDate)
        let months = parts.month ?? 0
        
        self = switch (months, days) {
        case (2..., _): .months(months)
        case (1, _) where parts.day == 0: .nextMonth
        case (_, ..<1): .today
        case (_, 1): .tomorrow
        case (_, _) where days.isMultiple(of: 7): .weeks(days / 7)
        default: .days(days)
        }
    }
}
