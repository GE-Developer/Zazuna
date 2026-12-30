//
//  CoreDataStackTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct CoreDataStackTests {
    @Test func modelStaysCloudKitCompatible() {
        for entity in CoreDataStack.model.entities {
            let name = entity.name ?? ""
            #expect(entity.uniquenessConstraints.isEmpty, "\(name)")
            
            for attribute in entity.attributesByName.values {
                #expect(attribute.isOptional || attribute.defaultValue != nil, "\(name).\(attribute.name)")
            }
            
            for relation in entity.relationshipsByName.values {
                let isAllowed = relation.isOptional && relation.inverseRelationship != nil && !relation.isOrdered
                #expect(isAllowed && relation.deleteRule != .denyDeleteRule, "\(name).\(relation.name)")
            }
        }
    }
    
    @Test func successfulRetryReloadsStoresCreatedWhileTheStoreWasClosed() throws {
        let url = try TestPlace.storeURL()
        try Stores.make(at: url, model: Stores.alienModel())
        
        let stack = CoreDataStack(storeURL: url)
        let categories = CategoryStore(stack: stack)
        let payments = PaymentStore(stack: stack, purchases: Fixture.purchases())
        #expect(!stack.isReady)
        #expect(categories.categories.isEmpty)
        
        Stores.remove(url)
        try Stores.make(at: url, model: CoreDataStack.model)
        stack.load()
        
        #expect(stack.isReady)
        #expect(categories.categories.count == 1)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        _ = payments
    }
    
    @Test func recoveredOpenRefreshesTheChats() throws {
        let url = try TestPlace.storeURL()
        try Stores.make(at: url, model: Stores.alienModel())
        
        let stack = CoreDataStack(storeURL: url)
        let chats = AssistantStore(stack: stack)
        let revision = chats.revision
        #expect(!stack.isReady)
        
        Stores.remove(url)
        try Stores.make(at: url, model: CoreDataStack.model)
        stack.load()
        
        #expect(stack.isReady)
        #expect(chats.revision == revision + 1)
        #expect(chats.hasChats())
    }
    
    @Test func incompatibleStoreFailsWithoutCrashAndKeepsItsData() throws {
        let url = try TestPlace.storeURL()
        let alien = Stores.alienModel()
        try Stores.make(at: url, model: alien)
        
        let stack = CoreDataStack(storeURL: url)
        stack.load()
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        
        #expect(!stack.isReady)
        #expect(stack.failure == .load)
        #expect(throws: StoreFailure.unavailable) { try stack.save() }
        #expect(alien.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata))
    }
    
    @Test func memoryStoreIsReady() {
        let stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"))
        
        #expect(stack.isReady)
        #expect(stack.failure == nil)
    }
    
    @Test func saveRollsBackWhenAChangeThrows() throws {
        let stack = memoryStack()
        let failure = CocoaError(.keyValueValidation)
        let payment = Fixture.payment(name: "Netflix")
        try PaymentStore(stack: stack, purchases: Fixture.purchases()).save(payment)
        let entity = try #require(try stack.first(PaymentEntity.self, id: payment.id))
        
        #expect(throws: failure) {
            try stack.save {
                entity.name = "Half-edited"
                throw failure
            }
        }
        
        #expect(!stack.context.hasChanges)
        #expect(entity.name == "Netflix")
    }
    
    @Test func saveRollsBackWhenTheStoreDidNotOpen() throws {
        let file = try TestPlace.storeURL()
        try Data().write(to: file)
        let stack = CoreDataStack(storeURL: file.appending(path: "Store.sqlite"))
        
        #expect(!stack.isReady)
        #expect(throws: StoreFailure.unavailable) {
            try stack.save { _ = PaymentEntity(context: stack.context) }
        }
        #expect(!stack.context.hasChanges)
    }
    
    @Test func stackDeletesOnlyARecordItHas() throws {
        let usage = try Usage()
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB")
        try usage.assets.save(flat)
        
        #expect(try !usage.stack.delete(AssetEntity.self, id: UUID()))
        #expect(try usage.stack.count(of: AssetEntity.self) == 1)
        #expect(try usage.stack.delete(AssetEntity.self, id: flat.id))
        #expect(try usage.stack.first(AssetEntity.self, id: flat.id) == nil)
    }
}

@MainActor
struct CategorySeedTests {
    @Test func freshStoreGetsPresetsOfEveryKindOnce() throws {
        let url = try TestPlace.storeURL()
        _ = CoreDataStack(storeURL: url, seedsCategories: true)
        let reopened = CoreDataStack(storeURL: url, seedsCategories: true)
        let store = CategoryStore(stack: reopened)
        
        for kind in CategoryKind.allCases {
            #expect(store.categories(of: kind).compactMap(\.preset) == DefaultCategory.presets(for: kind))
        }
        
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        #expect(metadata[CategorySeed.metadataKey] as? Bool == true)
    }
    
    @Test func seedingIsNotRepeatedEvenIfTheUserDeletedEverything() async throws {
        let url = try TestPlace.storeURL()
        let stack = CoreDataStack(storeURL: url, seedsCategories: true)
        let store = CategoryStore(stack: stack)
        
        for category in store.categories {
            try await store.delete(category)
        }
        
        let reopened = CoreDataStack(storeURL: url, seedsCategories: true)
        
        #expect(try reopened.count(of: CategoryEntity.self) == 0)
    }
}
