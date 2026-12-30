//
//  ServiceCatalogTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ServiceCatalogTests {
    private let catalog = Catalog.services
    
    @Test func noTwoServicesShareASpelling() {
        let keys = catalog.services.flatMap { service in
            Set(([service.name] + service.otherNames).map { ServiceName($0).key })
        }
        
        #expect(catalog.services.count > 100)
        #expect(Dictionary(grouping: keys) { $0 }.filter { $1.count > 1 }.isEmpty)
    }
    
    @Test(arguments: [
        ("нетфликс", "Netflix"),
        ("NETFLIX", "Netflix"),
        ("ютуб премиум", "YouTube Premium"),
        ("Disney Plus", "Disney+"),
        ("Apple TV+", "Apple TV"),
        ("Amazon Prime Video", "Prime Video"),
        ("New York Times", "The New York Times"),
        ("кинопоиск", "Кинопоиск"),
        ("kinopoisk", "Kinopoisk"),
        ("яндекс плюс", "Яндекс Плюс")
    ])
    func aSpellingBecomesTheOfficialName(_ spelling: String, _ name: String) {
        #expect(catalog.service(named: spelling)?.name == name)
    }
    
    @Test(arguments: [
        ("ChatGPT Plus", "chatgpt.com"),
        ("Netflix Premium", "netflix.com"),
        ("iCloud 200 GB", "icloud.com"),
        ("Telegram", "telegram.org")
    ])
    func aPlanKeepsItsNameAndTakesTheLookOfItsService(_ name: String, _ website: String) {
        let service = catalog.service(named: name)
        
        #expect(service?.name == name)
        #expect(service?.website == website)
    }
    
    @Test(arguments: ["Apple", "Premium", "Аренда", "Netflix and Hulu", "", "+"])
    func anotherNameIsNotAService(_ name: String) {
        #expect(catalog.service(named: name) == nil)
    }
    
    @Test func twoSpellingsAreOneServiceButTwoPlansAreNot() {
        #expect(catalog.isSame("нетфликс", "Netflix", for: .subscription))
        #expect(catalog.isSame("Yandex Plus", "Яндекс Плюс", for: .subscription))
        #expect(!catalog.isSame("ChatGPT Plus", "ChatGPT Pro", for: .subscription))
        #expect(!catalog.isSame("Amazon Prime", "Prime Video", for: .subscription))
        #expect(!catalog.isSame("Microsoft 365", "Microsoft 365 Copilot", for: .subscription))
        #expect(!catalog.isSame("Спортзал", "Спортзал", for: .subscription))
    }
    
    @Test func aBillIsAServiceOnlyAtHome() {
        #expect(catalog.service(named: "Клод", for: .subscription)?.name == "Claude")
        #expect(catalog.service(named: "Клод", for: .expense) == nil)
        #expect(!catalog.isSame("Клод", "Claude", for: .expense))
        #expect(catalog.service(named: "старлинк", for: .expense)?.name == "Starlink")
        #expect(catalog.isSame("Старлинк", "Starlink", for: .expense))
    }
    
    @Test func aServiceWithoutALogoTakesTheIconOfItsOwnApp() {
        let namesake = IconSuggestion(bundleID: "com.meitu.wink", name: "Wink: Video Enhancer", icon: .image(url: "https://example.com/other.png"))
        let own = IconSuggestion(bundleID: "ru.rt.itv", name: "Wink Кино", icon: .image(url: "https://example.com/own.png"))
        
        #expect(catalog.icon(for: "винк", among: [namesake, own]) == own.icon)
        #expect(catalog.icon(for: "Wink", among: [namesake]) == nil)
        #expect(catalog.icon(for: "Спортзал", among: [own]) == nil)
    }
    
    @Test func onlyAServiceWithoutALogoLooksForAnApp() {
        #expect(catalog.services.allSatisfy { $0.logo == nil || $0.bundleID == nil })
        #expect(Set(catalog.services.compactMap(\.bundleID)).count == catalog.services.count { $0.bundleID != nil })
    }
}
