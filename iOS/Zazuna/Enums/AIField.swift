//
//  AIField.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AIField: String, Codable, Sendable, CaseIterable {
    case amount
    case currency
    case date
    case category
    case note
    case cycle
    case goal
    case debt
    case debtKind
    
    init?(scanKey: String) {
        switch scanKey {
        case "total": self = .amount
        case "currency": self = .currency
        case "date": self = .date
        case "category": self = .category
        case "merchant": self = .note
        default: return nil
        }
    }
    
    init?(_ field: DraftField, in type: DraftType) {
        switch field {
        case .title, .note: self = .note
        case .amount, .saved: self = .amount
        case .currency: self = .currency
        case .date, .endDate, .deadline, .dueDate: self = .date
        case .category, .code: self = .category
        case .direction: self = Self.direction(of: type)
        case .cycle: self = .cycle
        case .goal: self = .goal
        case .debt where type == .repayment: self = .debt
        case .type, .asset, .debt, .reminder, .unsure: return nil
        }
    }
    
    private static func direction(of type: DraftType) -> AIField {
        switch type {
        case .debt: .debtKind
        case .repayment: .debt
        default: .category
        }
    }
}
