//
//  CashflowSide.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum CashflowSide: CaseIterable, Hashable {
    case outflow
    case income
    
    @MainActor
    var title: String {
        switch self {
        case .outflow: L10n("Trends.outflow")
        case .income: L10n("Income.title")
        }
    }
}
