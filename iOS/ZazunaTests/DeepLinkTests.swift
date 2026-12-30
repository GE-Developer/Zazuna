//
//  DeepLinkTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct DeepLinkTests {
    @Test func paymentLinkRoundTripsAndAcceptsALowercasedID() throws {
        let id = UUID()
        let url = try #require(DeepLink.payment(id).url)
        let lowercased = try #require(URL(string: "zazuna://payment/\(id.uuidString.lowercased())"))
        
        #expect(DeepLink(url) == .payment(id))
        #expect(DeepLink(lowercased) == .payment(id))
    }
    
    @Test func everyLinkSurvivesItsURL() throws {
        let id = UUID()
        
        for link in [DeepLink.payment(id), .payments, .premium, .spend, .spends] {
            let url = try #require(link.url)
            #expect(DeepLink(url) == link, "\(url)")
        }
    }
    
    @Test func foreignOrBrokenURLsOpenNothing() throws {
        let urls = [
            "https://zazuna.app/payment/\(UUID().uuidString)",
            "zazuna://payment/not-a-uuid",
            "zazuna://payment",
            "zazuna://asset/\(UUID().uuidString)",
            "zazuna:",
            "other://spend"
        ]
        
        for text in urls {
            let url = try #require(URL(string: text))
            #expect(DeepLink(url) == nil, "\(text)")
        }
    }
}
