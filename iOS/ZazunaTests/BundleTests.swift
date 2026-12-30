//
//  BundleTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct BundleTests {
    @Test func noTextUsesDotSeparators() throws {
        let values = try Catalog.values()
        
        #expect(!values.isEmpty)
        #expect(!values.contains { $0.contains(" · ") })
        #expect(!values.contains { $0.contains("•") })
    }
    
    @Test func propertyListHasEveryLink() {
        let links: [Plist.Key] = [.exchangeRatesURL, .exchangeRatesMirrorURL, .iconSearchURL]
        
        for key in links {
            #expect(URL(string: Plist.get(key))?.scheme == "https", "\(key.rawValue)")
        }
        
        #expect(!Plist.get(.revenueCatAPIKey).isEmpty)
    }
}
