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
    private func storeURL() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Account \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "Store.sqlite")
    }
    
    private func flat() -> Asset {
        Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
    }
    
    @Test func eraseRemovesRecordsAndSeedsCategoriesAgain() throws {
        let stack = CoreDataStack(storeURL: try storeURL(), upgrades: DataUpgrade.allCases)
        try AssetStore(stack: stack).save(flat())
        let categories = try stack.count(of: CategoryEntity.self)
        
        #expect(stack.hasRecords(besides: [CategoryEntity.self]))
        
        stack.erase()
        
        #expect(stack.isReady)
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        #expect(try stack.count(of: CategoryEntity.self) == categories)
    }
    
    @Test func eraseRefreshesStoresThatAreAlreadyOpen() throws {
        let stack = CoreDataStack(storeURL: try storeURL(), upgrades: DataUpgrade.allCases)
        let store = AssetStore(stack: stack)
        let asset = flat()
        try store.save(asset)
        
        #expect(store.asset(id: asset.id) != nil)
        
        stack.erase()
        
        #expect(store.asset(id: asset.id) == nil)
    }
    
    @Test func eraseRemovesTheMigrationBackup() throws {
        let url = try storeURL()
        let stack = CoreDataStack(storeURL: url)
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel())
        let folder = backup.pendingURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: backup.pendingURL)
        
        stack.erase()
        
        #expect(!FileManager.default.fileExists(atPath: folder.path(percentEncoded: false)))
    }
    
    @Test func categoriesAloneDoNotCountAsData() {
        let stack = Fixture.seededStack()
        
        #expect(!stack.hasRecords(besides: [CategoryEntity.self]))
        #expect(stack.hasRecords(besides: []))
    }
    
    @Test func onlyAccountKeysAreErasedWithTheData() {
        let scoped = Set(AppStorageKey.allCases.filter(\.isUserScoped).map(\.key))
        
        #expect(scoped == ["profileName", "termsAcceptedAt", "wipeRequested", "cachedEntitlement", "ownerUserID", "keptDataSince", "baseCurrency", "entryCurrency"])
        #expect(!AppStorageKey.installID.isUserScoped)
        #expect(!AppStorageKey.pendingPasswordAccount.isUserScoped)
    }
}

struct AuthValidatorTests {
    @Test func emailIsTrimmedAndLowercased() {
        #expect(AuthValidator.normalizedEmail("  Anna@Example.COM \n") == "anna@example.com")
    }
    
    @Test func emailNeedsNameDomainAndZone() {
        #expect(AuthValidator.isValidEmail("anna@example.com"))
        #expect(AuthValidator.isValidEmail("a.b+c@mail.example.org"))
        #expect(!AuthValidator.isValidEmail("anna@example"))
        #expect(!AuthValidator.isValidEmail("@example.com"))
        #expect(!AuthValidator.isValidEmail("anna@@example.com"))
        #expect(!AuthValidator.isValidEmail("an na@example.com"))
        #expect(!AuthValidator.isValidEmail("anna@example.c"))
        #expect(!AuthValidator.isValidEmail("anna@.com"))
    }
    
    @Test func passwordNeedsEightCharacters() {
        #expect(!AuthValidator.isValidPassword("1234567"))
        #expect(AuthValidator.isValidPassword("12345678"))
    }
    
    @Test func codeKeepsSixLatinDigits() {
        #expect(AuthValidator.normalizedCode("12 34-56 78") == "123456")
        #expect(AuthValidator.normalizedCode("١٢٣٤٥٦") == "")
        #expect(AuthValidator.isValidCode(" 123456 "))
        #expect(!AuthValidator.isValidCode("12345"))
    }
}
