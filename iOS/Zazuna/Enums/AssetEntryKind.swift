//
//  AssetEntryKind.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AssetEntryKind: String, CaseIterable, Identifiable {
    case expense
    case income
    
    var id: String { rawValue }
    
    var sign: Decimal {
        self == .income ? 1 : -1
    }
    
    @MainActor
    var title: String {
        switch self {
        case .expense: L10n("Ledger.expense")
        case .income: L10n("Ledger.income")
        }
    }
    
    static func preferred(for category: AssetCategory) -> AssetEntryKind {
        switch category {
        case .deposits, .securities, .crypto: .income
        default: .expense
        }
    }
}
