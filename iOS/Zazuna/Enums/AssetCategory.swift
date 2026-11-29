//
//  AssetCategory.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssetCategory: String, CaseIterable, Identifiable {
    case realEstate
    case vehicles
    case deposits
    case cash
    case securities
    case crypto
    case business
    case valuables
    case other
    
    var id: String { rawValue }
    
    var icon: AssetIcon {
        switch self {
        case .realEstate: .house
        case .vehicles: .car
        case .deposits: .bank
        case .cash: .cash
        case .securities: .stocks
        case .crypto: .crypto
        case .business: .store
        case .valuables: .jewelry
        case .other: .box
        }
    }
    
    var icons: [AssetIcon] {
        switch self {
        case .realEstate: [.house, .apartment, .land, .garage]
        case .vehicles: [.car, .scooter, .bicycle, .boat]
        case .deposits: [.bank, .interest, .card]
        case .cash: [.cash, .card, .lent]
        case .securities: [.stocks, .briefcase]
        case .crypto: [.crypto, .computer]
        case .business: [.store, .briefcase, .computer]
        case .valuables: [.jewelry, .watch, .art, .camera, .furniture]
        case .other: [.box, .lent, .computer, .camera, .furniture, .art]
        }
    }
    
    var colorIndex: Int? {
        switch self {
        case .realEstate: 0
        case .vehicles: 2
        case .cash: 3
        case .valuables: 4
        case .business: 5
        case .deposits: 8
        case .securities: 9
        case .crypto: 11
        case .other: nil
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .realEstate: L10n("AssetCategory.realEstate")
        case .vehicles: L10n("AssetCategory.vehicles")
        case .deposits: L10n("AssetCategory.deposits")
        case .cash: L10n("AssetCategory.cash")
        case .securities: L10n("AssetCategory.securities")
        case .crypto: L10n("AssetCategory.crypto")
        case .business: L10n("AssetCategory.business")
        case .valuables: L10n("AssetCategory.valuables")
        case .other: L10n("AssetCategory.other")
        }
    }
}
