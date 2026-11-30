//
//  AppLink.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AppLink {
    case privacy
    case terms
    case developer
    case exchangeRates
    case iconSearch
    case serviceLogos
    case subscriptions
    case settings
    case appStore
    case review
    
    var url: URL? {
        URL(string: address)
    }
    
    private var address: String {
        switch self {
        case .privacy: Plist.get(.privacyPolicy)
        case .terms: Plist.get(.termsOfUse)
        case .developer: Plist.get(.developerLink)
        case .exchangeRates: "https://github.com/fawazahmed0/exchange-api"
        case .iconSearch: "https://performance-partners.apple.com/search-api"
        case .serviceLogos: "https://simpleicons.org"
        case .subscriptions: "https://apps.apple.com/account/subscriptions"
        case .settings: "app-settings:"
        case .appStore: appStoreAddress
        case .review: appStoreAddress.isEmpty ? "" : appStoreAddress + "?action=write-review"
        }
    }
    
    private var appStoreAddress: String {
        let id = Plist.get(.appID)
        return id.isEmpty ? "" : "https://apps.apple.com/app/id" + id
    }
}
