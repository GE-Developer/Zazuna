//
//  SpendItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SpendItem: Identifiable, Hashable {
    let spend: Spend
    let category: PaymentCategory?
    let color: ShareColor
    let title: String
    let subtitle: String?
    let amount: MoneyStrings
    
    let convertedText: String?
    let setAsideText: String?
    let accessibilityLabel: String
    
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
}
