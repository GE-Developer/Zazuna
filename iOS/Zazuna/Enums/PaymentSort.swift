//
//  PaymentSort.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum PaymentSort: String, CaseIterable, Identifiable {
    case custom
    case dueDate
    case name
    case lowestCost
    case highestCost
    case startDate
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .custom: L10n("PaymentSort.custom")
        case .dueDate: L10n("PaymentSort.dueDate")
        case .name: L10n("PaymentSort.name")
        case .lowestCost: L10n("PaymentSort.lowestCost")
        case .highestCost: L10n("PaymentSort.highestCost")
        case .startDate: L10n("PaymentSort.startDate")
        }
    }
}
