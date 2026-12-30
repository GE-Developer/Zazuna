//
//  DebtCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DebtCategory: String, Identifiable {
    case mortgage
    case loan
    case carLoan
    case card
    case installment
    case study
    case personal
    case work
    case deposit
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
        case .work: L10n("DebtCategory.work")
        case .deposit: L10n("DebtCategory.deposit")
        case .other: L10n("AssetCategory.other")
        }
    }
    
    static func choices(for kind: DebtKind) -> [DebtCategory] {
        switch kind {
        case .borrowed: [.mortgage, .loan, .carLoan, .card, .installment, .study, .personal, .other]
        case .lent: [.personal, .work, .deposit, .other]
        }
    }
    
    static func preferred(for kind: DebtKind) -> DebtCategory {
        switch kind {
        case .borrowed: .loan
        case .lent: .personal
        }
    }
    
    static func fitting(_ category: DebtCategory, for kind: DebtKind) -> DebtCategory {
        choices(for: kind).contains(category) ? category : .other
    }
}
