//
//  DayPeriod.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum DayPeriod: CaseIterable {
    case morning
    case afternoon
    case evening
    case night
    
    init(hour: Int) {
        switch hour {
        case 5..<12: self = .morning
        case 12..<18: self = .afternoon
        case 18..<23: self = .evening
        default: self = .night
        }
    }
    
    init(date: Date, calendar: Calendar = .current) {
        self.init(hour: calendar.component(.hour, from: date))
    }
    
    @MainActor
    var greeting: String {
        switch self {
        case .morning: L10n("Greeting.morning")
        case .afternoon: L10n("Greeting.afternoon")
        case .evening: L10n("Greeting.evening")
        case .night: L10n("Greeting.night")
        }
    }
    
    @MainActor
    func greeting(name: String) -> String {
        let isolated = "\u{2068}\(name)\u{2069}"
        
        return switch self {
        case .morning: L10n("Greeting.Named.morning \(isolated)")
        case .afternoon: L10n("Greeting.Named.afternoon \(isolated)")
        case .evening: L10n("Greeting.Named.evening \(isolated)")
        case .night: L10n("Greeting.Named.night \(isolated)")
        }
    }
    
    @MainActor
    static func greeting(at date: Date, name: String?) -> String {
        let period = DayPeriod(date: date)
        guard let name, !name.isEmpty else { return period.greeting }
        return period.greeting(name: name)
    }
}
