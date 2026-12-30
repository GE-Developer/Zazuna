//
//  OwnerReportItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct OwnerReportItem {
    let registered: String
    let subscribed: String
    let cost: String
    let tokens: String
    let openAI: OpenAIMoneyItem
    let people: [OwnerPersonItem]
    let footer: String?
}
