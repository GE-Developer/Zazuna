//
//  AssetIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AssetIcon: String, CaseIterable, Identifiable {
    case house
    case apartment
    case land
    case garage
    case car
    case scooter
    case bicycle
    case boat
    case bank
    case interest
    case cash
    case card
    case stocks
    case crypto
    case store
    case briefcase
    case jewelry
    case watch
    case art
    case computer
    case camera
    case furniture
    case box
    case lent
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .house: L10n("AssetIcon.house")
        case .apartment: L10n("AssetIcon.apartment")
        case .land: L10n("AssetIcon.land")
        case .garage: L10n("AssetIcon.garage")
        case .car: L10n("AssetIcon.car")
        case .scooter: L10n("AssetIcon.scooter")
        case .bicycle: L10n("AssetIcon.bicycle")
        case .boat: L10n("AssetIcon.boat")
        case .bank: L10n("AssetIcon.bank")
        case .interest: L10n("AssetIcon.interest")
        case .cash: L10n("AssetIcon.cash")
        case .card: L10n("AssetIcon.card")
        case .stocks: L10n("AssetIcon.stocks")
        case .crypto: L10n("AssetIcon.crypto")
        case .store: L10n("AssetIcon.store")
        case .briefcase: L10n("AssetIcon.briefcase")
        case .jewelry: L10n("AssetIcon.jewelry")
        case .watch: L10n("AssetIcon.watch")
        case .art: L10n("AssetIcon.art")
        case .computer: L10n("AssetIcon.computer")
        case .camera: L10n("AssetIcon.camera")
        case .furniture: L10n("AssetIcon.furniture")
        case .box: L10n("AssetIcon.box")
        case .lent: L10n("AssetIcon.lent")
        }
    }
}
