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
    case ai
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
        case .privacy: server("privacy") ?? ""
        case .terms: server("terms") ?? ""
        case .developer: server("developer") ?? ""
        case .exchangeRates: server("exchange_rates") ?? "https://github.com/fawazahmed0/exchange-api"
        case .ai: server("ai") ?? "https://openai.com/enterprise-privacy"
        case .iconSearch: server("icon_search") ?? "https://performance-partners.apple.com/search-api"
        case .serviceLogos: server("service_logos") ?? "https://simpleicons.org"
        case .subscriptions: "https://apps.apple.com/account/subscriptions"
        case .settings: "app-settings:"
        case .appStore: storeAddress
        case .review: storeAddress.isEmpty ? "" : storeAddress + "?action=write-review"
        }
    }
    
    private var storeAddress: String {
        server("app_store") ?? ""
    }
    
    private func server(_ key: String) -> String? {
        let links = UserDefaults.standard.dictionary(forKey: AppStorageKey.serverLinks.key)
        guard let value = links?[key] as? String, value.hasPrefix("https://"), URL(string: value) != nil else { return nil }
        return value
    }
}
