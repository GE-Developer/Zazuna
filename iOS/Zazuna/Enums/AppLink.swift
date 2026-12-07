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
        case .privacy: server("privacy") ?? Plist.get(.privacyPolicy)
        case .terms: server("terms") ?? Plist.get(.termsOfUse)
        case .developer: server("developer") ?? Plist.get(.developerLink)
        case .exchangeRates: server("exchange_rates") ?? "https://github.com/fawazahmed0/exchange-api"
        case .iconSearch: server("icon_search") ?? "https://performance-partners.apple.com/search-api"
        case .serviceLogos: server("service_logos") ?? "https://simpleicons.org"
        case .subscriptions: "https://apps.apple.com/account/subscriptions"
        case .settings: "app-settings:"
        case .appStore: storeAddress
        case .review: storeAddress.isEmpty ? "" : storeAddress + "?action=write-review"
        }
    }
    
    private var appStoreAddress: String {
        let id = Plist.get(.appID)
        return id.isEmpty ? "" : "https://apps.apple.com/app/id" + id
    }
    
    private var storeAddress: String {
        server("app_store") ?? appStoreAddress
    }
    
    private func server(_ key: String) -> String? {
        let links = UserDefaults.standard.dictionary(forKey: AppStorageKey.serverLinks.key)
        guard let value = links?[key] as? String, value.hasPrefix("https://"), URL(string: value) != nil else { return nil }
        return value
    }
}
