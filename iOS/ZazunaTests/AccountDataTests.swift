//
//  AccountDataTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct AccountDataTests {
    private func flat() -> Asset {
        Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
    }
    
    @Test func eraseRemovesRecordsAndSeedsCategoriesAgain() throws {
        let stack = CoreDataStack(storeURL: try TestPlace.storeURL(), seedsCategories: true)
        try AssetStore(stack: stack, purchases: Fixture.purchases()).save(flat())
        let categories = try stack.count(of: CategoryEntity.self)
        
        #expect(stack.hasRecords(besides: [CategoryEntity.self]))
        
        stack.erase()
        
        #expect(stack.isReady)
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        #expect(try stack.count(of: CategoryEntity.self) == categories)
    }
    
    @Test func eraseRefreshesStoresThatAreAlreadyOpen() throws {
        let stack = CoreDataStack(storeURL: try TestPlace.storeURL(), seedsCategories: true)
        let store = AssetStore(stack: stack, purchases: Fixture.purchases())
        let asset = flat()
        try store.save(asset)
        
        #expect(store.asset(id: asset.id) != nil)
        
        stack.erase()
        
        #expect(store.asset(id: asset.id) == nil)
    }
    
    @Test func categoriesAloneDoNotCountAsData() {
        let stack = Fixture.seededStack()
        
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        #expect(stack.hasRecords(besides: []))
    }
    
    @Test func onlyAccountKeysAreErasedWithTheData() {
        let scoped = Set(AppStorageKey.allCases.filter(\.isUserScoped).map(\.key))
        
        #expect(scoped == ["profileName", "termsAcceptedAt", "wipeRequested", "cachedGrant", "ownerUserID", "keptDataSince", "baseCurrency", "entryCurrency", "isBalanceOn", "assistantShown", "aiConsent"])
        #expect(!AppStorageKey.installID.isUserScoped)
        #expect(!AppStorageKey.pendingPasswordAccount.isUserScoped)
    }
}
