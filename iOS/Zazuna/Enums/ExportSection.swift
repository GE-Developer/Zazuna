//
//  ExportSection.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum ExportSection: String, CaseIterable, Identifiable {
    case payments
    case spends
    case income
    case goals
    case debts
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .payments: L10n("Export.payments")
        case .spends: L10n("Export.spends")
        case .income: L10n("Export.income")
        case .goals: L10n("Segment.goals")
        case .debts: L10n("Segment.debts")
        }
    }
}
