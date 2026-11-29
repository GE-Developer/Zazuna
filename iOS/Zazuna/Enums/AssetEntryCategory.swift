//
//  AssetEntryCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssetEntryCategory: String, CaseIterable, Identifiable {
    case rent
    case compensation
    case rides
    case interest
    case dividends
    case coupons
    case staking
    case sale
    case revenue
    case cleaning
    case utilities
    case repairs
    case supplies
    case taxes
    case insurance
    case mortgage
    case fuel
    case service
    case wash
    case parking
    case fines
    case purchases
    case salaries
    case ads
    case fees
    case maintenance
    case storage
    case other
    
    var id: String { rawValue }
    
    var shareID: String? {
        self == .other ? nil : rawValue
    }
    
    var colorIndex: Int? {
        switch self {
        case .mortgage, .parking, .rent: 0
        case .supplies, .fuel, .purchases: 1
        case .utilities, .storage, .fines: 3
        case .salaries: 4
        case .insurance, .ads: 6
        case .repairs, .service, .maintenance: 8
        case .taxes: 9
        case .fees: 10
        case .cleaning, .wash: 11
        default: nil
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .rent: L10n("EntryCategory.rent")
        case .compensation: L10n("EntryCategory.compensation")
        case .rides: L10n("EntryCategory.rides")
        case .interest: L10n("EntryCategory.interest")
        case .dividends: L10n("EntryCategory.dividends")
        case .coupons: L10n("EntryCategory.coupons")
        case .staking: L10n("EntryCategory.staking")
        case .sale: L10n("EntryCategory.sale")
        case .revenue: L10n("EntryCategory.revenue")
        case .cleaning: L10n("EntryCategory.cleaning")
        case .utilities: L10n("EntryCategory.utilities")
        case .repairs: L10n("EntryCategory.repairs")
        case .supplies: L10n("EntryCategory.supplies")
        case .taxes: L10n("EntryCategory.taxes")
        case .insurance: L10n("EntryCategory.insurance")
        case .mortgage: L10n("EntryCategory.mortgage")
        case .fuel: L10n("EntryCategory.fuel")
        case .service: L10n("EntryCategory.service")
        case .wash: L10n("EntryCategory.wash")
        case .parking: L10n("EntryCategory.parking")
        case .fines: L10n("EntryCategory.fines")
        case .purchases: L10n("EntryCategory.purchases")
        case .salaries: L10n("EntryCategory.salaries")
        case .ads: L10n("EntryCategory.ads")
        case .fees: L10n("EntryCategory.fees")
        case .maintenance: L10n("EntryCategory.maintenance")
        case .storage: L10n("EntryCategory.storage")
        case .other: L10n("EntryCategory.other")
        }
    }
    
    static func choices(for category: AssetCategory, kind: AssetEntryKind) -> [AssetEntryCategory] {
        (kind == .income ? incomes(for: category) : expenses(for: category)) + [.other]
    }
    
    private static func incomes(for category: AssetCategory) -> [AssetEntryCategory] {
        switch category {
        case .realEstate: [.rent, .compensation]
        case .vehicles: [.rides, .rent]
        case .deposits, .cash: [.interest]
        case .securities: [.dividends, .coupons, .interest, .sale]
        case .crypto: [.staking, .interest, .sale]
        case .business: [.revenue]
        case .valuables, .other: [.sale, .rent]
        }
    }
    
    private static func expenses(for category: AssetCategory) -> [AssetEntryCategory] {
        switch category {
        case .realEstate: [.cleaning, .utilities, .repairs, .supplies, .taxes, .insurance, .mortgage]
        case .vehicles: [.fuel, .service, .wash, .parking, .insurance, .fines, .taxes]
        case .deposits, .securities, .crypto: [.fees, .taxes]
        case .business: [.purchases, .salaries, .rent, .taxes, .ads, .fees]
        case .cash, .valuables, .other: [.maintenance, .storage, .insurance]
        }
    }
}
