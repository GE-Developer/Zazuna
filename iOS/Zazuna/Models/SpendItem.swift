//
//  SpendItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendItem: Identifiable, Hashable {
    var subtitle: String?
    var accessibilityLabel: String
    
    var id: UUID { spend.id }
    
    var isIncome: Bool {
        spend.kind == .income
    }
    
    var isRecurring: Bool {
        spend.planID != nil
    }
    
    var canRepeat: Bool {
        !isRecurring
    }
    
    var valueSubtitle: String? {
        let texts = [convertedText, setAsideText].compactMap(\.self)
        return texts.isEmpty ? nil : texts.joined(separator: "\n")
    }
    
    let spend: Spend
    let category: PaymentCategory?
    let color: ShareColor
    let title: String
    let amount: MoneyStrings
    
    let convertedText: String?
    let setAsideText: String?
}
