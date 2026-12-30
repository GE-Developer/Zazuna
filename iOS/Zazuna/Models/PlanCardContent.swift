//
//  PlanCardContent.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct PlanCardContent: Identifiable, Equatable {
    let id: PremiumProduct
    let title: String
    let badge: String?
    let trial: String?
    let detail: String
    let price: String
    let period: String?
    let accessibilityLabel: String
}
