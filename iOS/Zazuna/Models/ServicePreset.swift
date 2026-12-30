//
//  ServicePreset.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ServicePreset: Decodable, Identifiable, Hashable {
    var id: String { name }
    
    var icon: PaymentIcon {
        if let expense { return .expense(expense) }
        return logo.map { PaymentIcon.logo($0) } ?? .letter
    }
    
    var otherNames: [String] {
        [localName].compactMap(\.self) + (aliases ?? [])
    }
    
    var name: String
    var localName: String?
    var aliases: [String]?
    var bundleID: String?
    
    let website: String
    let category: DefaultCategory
    let colorHex: String
    let isPopular: Bool
    let cycle: BillingCycle?
    let logo: String?
    let expense: ExpensePreset?
}
