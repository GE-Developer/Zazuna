//
//  PaymentIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PaymentIcon: Hashable {
    case letter
    case logo(String)
    case image(url: String)
    case expense(ExpensePreset)
    
    var storedValue: String? {
        switch self {
        case .letter: nil
        case .logo(let name): Self.logoPrefix + name
        case .image(let url): url
        case .expense(let preset): Self.expensePrefix + preset.rawValue
        }
    }
    
    var imageURL: String? {
        guard case .image(let url) = self else { return nil }
        return url
    }
    
    private static let logoPrefix = "logo:"
    private static let expensePrefix = "expense:"
    
    init(storedValue: String?) {
        guard let storedValue else {
            self = .letter
            return
        }
        
        if storedValue.hasPrefix(Self.logoPrefix) {
            self = .logo(String(storedValue.dropFirst(Self.logoPrefix.count)))
        } else if storedValue.hasPrefix(Self.expensePrefix) {
            let preset = ExpensePreset(rawValue: String(storedValue.dropFirst(Self.expensePrefix.count)))
            self = preset.map { Self.expense($0) } ?? .letter
        } else {
            self = .image(url: storedValue)
        }
    }
}
