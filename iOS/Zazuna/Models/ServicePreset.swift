//
//  ServicePreset.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ServicePreset: Decodable, Identifiable, Hashable {
    let name: String
    let website: String
    let category: DefaultCategory
    let colorHex: String
    let isPopular: Bool
    let cycle: BillingCycle?
    let logo: String?
    let expense: ExpensePreset?
    
    var id: String { name }
    
    var icon: PaymentIcon {
        if let expense { return .expense(expense) }
        return logo.map(PaymentIcon.logo) ?? .letter
    }
}
