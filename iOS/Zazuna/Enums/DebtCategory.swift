//
//  DebtCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DebtCategory: String, CaseIterable, Identifiable {
    case mortgage
    case loan
    case carLoan
    case card
    case installment
    case study
    case personal
    case other
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .mortgage: L10n("DebtCategory.mortgage")
        case .loan: L10n("DebtCategory.loan")
        case .carLoan: L10n("DebtCategory.carLoan")
        case .card: L10n("DebtCategory.card")
        case .installment: L10n("DebtCategory.installment")
        case .study: L10n("DebtCategory.study")
        case .personal: L10n("DebtCategory.personal")
        case .other: L10n("AssetCategory.other")
        }
    }
}
