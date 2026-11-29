//
//  DefaultCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DefaultCategory: String, Codable, CaseIterable, Identifiable {
    case entertainment
    case fitness
    case lifestyle
    case productivity
    case food
    case home
    case finance
    case shopping
    case social
    case cloud
    
    // MARK: - Expenses
    case housing
    case utilities
    case communication
    case loans
    case insurance
    case taxes
    case transport
    case education
    case health
    case family
    
    // MARK: - Spending
    case groceries
    case dining
    case rides
    case purchases
    case leisure
    case household
    case wellness
    case gifts
    
    // MARK: - Income
    case salary
    case bonus
    case sideJob
    case presents
    case cashback
    case interest
    case refunds
    case sales
    
    var id: String { rawValue }
    
    var kind: CategoryKind {
        switch self {
        case .entertainment, .fitness, .lifestyle, .productivity, .food,
             .home, .finance, .shopping, .social, .cloud:
            .subscription
        case .housing, .utilities, .communication, .loans, .insurance,
             .taxes, .transport, .education, .health, .family:
            .expense
        case .groceries, .dining, .rides, .purchases, .leisure, .household, .wellness, .gifts:
            .spending
        case .salary, .bonus, .sideJob, .presents, .cashback, .interest, .refunds, .sales:
            .income
        }
    }
    
    var colorIndex: Int {
        switch self {
        case .home, .housing, .groceries, .sideJob: 0
        case .food, .dining: 1
        case .fitness, .transport, .rides, .salary: 2
        case .utilities, .cashback: 3
        case .social, .family, .bonus: 4
        case .finance, .health, .wellness: 5
        case .entertainment, .taxes, .refunds: 6
        case .productivity, .loans, .household: 8
        case .lifestyle, .education, .leisure, .interest: 9
        case .shopping, .insurance, .purchases, .sales: 10
        case .cloud, .communication, .gifts, .presents: 11
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .entertainment: L10n("Category.entertainment")
        case .fitness: L10n("Category.fitness")
        case .lifestyle: L10n("Category.lifestyle")
        case .productivity: L10n("Category.productivity")
        case .food: L10n("Category.food")
        case .home: L10n("Category.home")
        case .finance: L10n("Category.finance")
        case .shopping: L10n("Category.shopping")
        case .social: L10n("Category.social")
        case .cloud: L10n("Category.cloud")
        case .housing: L10n("Category.housing")
        case .utilities: L10n("Category.utilities")
        case .communication: L10n("Category.communication")
        case .loans: L10n("Category.loans")
        case .insurance: L10n("Category.insurance")
        case .taxes: L10n("Category.taxes")
        case .transport: L10n("Category.transport")
        case .education: L10n("Category.education")
        case .health: L10n("Category.health")
        case .family: L10n("Category.family")
        case .groceries: L10n("Category.groceries")
        case .dining: L10n("Category.dining")
        case .rides: L10n("Category.rides")
        case .purchases: L10n("Category.purchases")
        case .leisure: L10n("Category.leisure")
        case .household: L10n("Category.household")
        case .wellness: L10n("Category.wellness")
        case .gifts: L10n("Category.gifts")
        case .salary: L10n("Category.salary")
        case .bonus: L10n("Category.bonus")
        case .sideJob: L10n("Category.sideJob")
        case .presents: L10n("Category.gifts")
        case .cashback: L10n("Category.cashback")
        case .interest: L10n("Category.interest")
        case .refunds: L10n("Category.refunds")
        case .sales: L10n("Category.sales")
        }
    }
    
    static func presets(for kind: CategoryKind) -> [Self] {
        allCases.filter { $0.kind == kind }
    }
}
