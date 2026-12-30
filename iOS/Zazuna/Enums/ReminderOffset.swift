//
//  ReminderOffset.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ReminderOffset: String, Codable, CaseIterable, Identifiable {
    case none
    case sameDay
    case oneDay
    case threeDays
    case oneWeek
    
    var id: String { rawValue }
    
    var daysBefore: Int? {
        switch self {
        case .none: nil
        case .sameDay: 0
        case .oneDay: 1
        case .threeDays: 3
        case .oneWeek: 7
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .none: L10n("ReminderOffset.none")
        case .sameDay: L10n("ReminderOffset.sameDay")
        case .oneDay: L10n("ReminderOffset.oneDay")
        case .threeDays: L10n("ReminderOffset.threeDays")
        case .oneWeek: L10n("ReminderOffset.oneWeek")
        }
    }
}
