//
//  JournalKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum JournalKind: String, CaseIterable, Identifiable {
    case spending
    case income
    
    var id: String { rawValue }
    
    var categoryKind: CategoryKind {
        switch self {
        case .spending: .spending
        case .income: .income
        }
    }
    
    @MainActor
    var newTitle: String {
        switch self {
        case .spending: L10n("Spends.new")
        case .income: L10n("Income.new")
        }
    }
    
    @MainActor
    var editTitle: String {
        switch self {
        case .spending: L10n("Spends.edit")
        case .income: L10n("Income.edit")
        }
    }
    
    @MainActor
    var addTitle: String {
        switch self {
        case .spending: L10n("Spends.add")
        case .income: L10n("Income.add")
        }
    }
    
    @MainActor
    var deleteTitle: String {
        switch self {
        case .spending: L10n("Spends.delete")
        case .income: L10n("Income.delete")
        }
    }
    
    @MainActor
    var emptyTitle: String {
        switch self {
        case .spending: L10n("Spends.Empty.title")
        case .income: L10n("Income.Empty.title")
        }
    }
    
    @MainActor
    var emptyMessage: String {
        switch self {
        case .spending: L10n("Spends.Empty.message")
        case .income: L10n("Income.Empty.message")
        }
    }
    
    @MainActor
    var exportName: String {
        switch self {
        case .spending: ExportSection.spends.title
        case .income: ExportSection.income.title
        }
    }
    
    @MainActor
    var emptyMonthText: String {
        switch self {
        case .spending: L10n("Spends.Empty.month")
        case .income: L10n("Income.Empty.month")
        }
    }
    
    @MainActor
    func deleteMessage(title: String) -> String {
        switch self {
        case .spending: String(format: L10n("Spends.Delete.message"), title)
        case .income: String(format: L10n("Income.Delete.message"), title)
        }
    }
}
