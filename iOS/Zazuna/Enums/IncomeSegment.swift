//
//  IncomeSegment.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum IncomeSegment: String, CaseIterable, Identifiable {
    case recurring
    case oneTime
    case goals
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .recurring: L10n("Segment.recurring")
        case .oneTime: L10n("Segment.oneTime")
        case .goals: L10n("Segment.goals")
        }
    }
    
    @MainActor
    var addTitle: String {
        switch self {
        case .recurring: L10n("Income.Plans.add")
        case .oneTime: JournalKind.income.addTitle
        case .goals: L10n("Goals.add")
        }
    }
}
