//
//  Plist.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct Plist {
    enum Key: String {
        case appID = "App ID"
        case developerLink = "Developer Link"
        case termsOfUse = "Terms of Use"
        case privacyPolicy = "Privacy Policy"
        case lifetimePurchase = "Lifetime Purchase"
        case monthlySubscription = "Monthly Subscription"
        case exchangeRatesURL = "Exchange Rates URL"
        case exchangeRatesMirrorURL = "Exchange Rates Mirror URL"
        case iconSearchURL = "Icon Search URL"
        case supabaseURL = "Supabase URL"
        case supabaseKey = "Supabase Key"
    }
    
    static private let plistName = "Property List"
    
    static private let values: [String: String] = {
        guard
            let url = Bundle(for: BundleToken.self).url(forResource: plistName, withExtension: "plist"),
            let data = try? Data(contentsOf: url),
            let dict = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any]
        else { return [:] }
        
        return dict.compactMapValues { $0 as? String }
    }()
    
    static func get(_ key: Key) -> String {
        values[key.rawValue] ?? ""
    }
}

// MARK: - Bundle
extension Plist {
    private final class BundleToken {}
}
