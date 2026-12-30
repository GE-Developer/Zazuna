//
//  OpenAIMoneyItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct OpenAIMoneyItem: Equatable {
    var value: MoneyStrings?
    var isLow = false
    var isInvitation = false
    
    let subtitle: String
    let canEnter: Bool
}
