//
//  MigrationTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
private enum Stores {
    static let modelURL = CoreDataStack.modelURL ?? URL(filePath: "/dev/null")
    static let plan = MigrationPlan(modelURL: modelURL)
    
    static var info: NSDictionary {
        NSDictionary(contentsOf: modelURL.appending(path: "VersionInfo.plist")) ?? [:]
    }
    
    static func model(_ version: ModelVersion) -> NSManagedObjectModel {
        NSManagedObjectModel(contentsOf: plan.url(of: version)) ?? NSManagedObjectModel()
    }
    
    static func editableCurrentModel() -> NSManagedObjectModel {
        (NSManagedObjectModel(contentsOf: modelURL)?.copy() as? NSManagedObjectModel) ?? NSManagedObjectModel()
    }
    
    static func url() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "Application Support \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appending(path: "Store.sqlite")
    }
    
    static func make(at url: URL, model: NSManagedObjectModel) throws -> [String: Int] {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        _ = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(.mainQueue)
        context.persistentStoreCoordinator = coordinator
        
        for entity in model.entities {
            let row = NSManagedObject(entity: entity, insertInto: context)
            entity.attributesByName.values.forEach { row.setValue(sample(of: $0), forKey: $0.name) }
        }
        
        try context.save()
        try coordinator.remove(coordinator.persistentStores[0])
        return Dictionary(uniqueKeysWithValues: model.entities.compactMap { $0.name }.map { ($0, 1) })
    }
    
    static func value(_ key: String, of entity: String, in stack: CoreDataStack) throws -> Any? {
        try stack.context.fetch(NSFetchRequest<NSManagedObject>(entityName: entity)).first?.value(forKey: key)
    }
    
    static func remove(_ url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path(percentEncoded: false) + suffix))
        }
    }
    
    static func count(_ entity: String, in stack: CoreDataStack) throws -> Int {
        try stack.context.count(for: NSFetchRequest<NSManagedObject>(entityName: entity))
    }
    
    private static func sample(of attribute: NSAttributeDescription) -> Any? {
        switch attribute.attributeType {
        case .stringAttributeType: attribute.name.lowercased().contains("day") ? "2026-11-28" : "Sample"
        case .decimalAttributeType: NSDecimalNumber(string: "1234.5")
        case .dateAttributeType: Date(timeIntervalSince1970: 1_790_000_000)
        case .booleanAttributeType: true
        case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType: 3
        case .UUIDAttributeType: UUID()
        default: nil
        }
    }
}

@MainActor
struct ModelVersionTests {
    @Test func bundleHoldsExactlyThePlannedVersionsWithFrozenChecksums() {
        let planned = Dictionary(uniqueKeysWithValues: ModelVersion.allCases.map { ($0.name, $0.checksum) })
        
        #expect(Stores.info["NSManagedObjectModel_VersionChecksums"] as? [String: String] == planned)
        #expect(Stores.plan.isValid)
    }
    
    @Test func currentVersionIsTheLastPlannedOne() {
        #expect(Stores.info["NSManagedObjectModel_CurrentVersionName"] as? String == ModelVersion.current.name)
        #expect(NSManagedObjectModel(contentsOf: Stores.modelURL)?.versionChecksum == ModelVersion.current.checksum)
    }
    
    @Test func versionsGoInARowDifferAndCarryTheirNumber() {
        #expect(ModelVersion.allCases.map(\.rawValue) == Array(1...ModelVersion.allCases.count))
        #expect(Set(ModelVersion.allCases.map(\.checksum)).count == ModelVersion.allCases.count)
        
        for version in ModelVersion.allCases {
            #expect(Stores.model(version).versionIdentifiers == [String(version.rawValue)])
        }
    }
    
    @Test func everyStepIsLightweightInferable() throws {
        for (current, next) in zip(ModelVersion.allCases, ModelVersion.allCases.dropFirst()) {
            _ = try NSMappingModel.inferredMappingModel(forSourceModel: Stores.model(current), destinationModel: Stores.model(next))
        }
    }
    
    @Test func modelStaysCloudKitCompatible() {
        for entity in Stores.model(.current).entities {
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
}

@MainActor
struct StoreMigrationTests {
    @Test(arguments: ModelVersion.allCases)
    func storeOfEveryVersionOpensWithItsData(version: ModelVersion) throws {
        let url = try Stores.url()
        let counts = try Stores.make(at: url, model: Stores.model(version))
        let stack = CoreDataStack(storeURL: url)
        
        #expect(stack.isReady)
        
        for (entity, count) in counts {
            #expect(try Stores.count(entity, in: stack) == count, "\(entity)")
        }
        
        #expect(try Stores.value("name", of: "PaymentEntity", in: stack) as? String == "Sample")
        #expect(try Stores.value("amount", of: "PaymentEntity", in: stack) as? NSDecimalNumber == NSDecimalNumber(string: "1234.5"))
        #expect(try Stores.value("day", of: "SpendEntity", in: stack) as? String == "2026-11-28")
    }
    
    @Test func phoneStoreWithCategoriesButNoDataVersionIsNotSeededAgain() throws {
        let url = try Stores.url()
        
        do {
            let old = CategoryStore(stack: CoreDataStack(storeURL: url))
            for kind in CategoryKind.allCases {
                _ = try old.add(name: "Своя", kind: kind)
            }
        }
        
        let stack = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        
        #expect(stack.isReady)
        #expect(try stack.count(of: CategoryEntity.self) == CategoryKind.allCases.count)
        #expect(metadata[DataUpgrade.metadataKey] as? Int == DataUpgrade.allCases.last?.rawValue)
    }
    
    @Test func unfinishedMigrationStartsAgainFromTheCopy() throws {
        let url = try Stores.url()
        let older = Stores.editableCurrentModel()
        older.entitiesByName["PaymentEntity"]?.properties.removeAll { $0.name == "website" }
        _ = try Stores.make(at: url, model: older)
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel(contentsOf: Stores.modelURL) ?? NSManagedObjectModel())
        try backup.prepare()
        Stores.remove(url)
        
        let stack = CoreDataStack(storeURL: url)
        
        #expect(stack.isReady)
        #expect(try Stores.count("PaymentEntity", in: stack) == 1)
        #expect(FileManager.default.fileExists(atPath: backup.lastURL.path(percentEncoded: false)))
    }
    
    @Test func emptyPendingFolderDoesNotBlockTheMigration() throws {
        let url = try Stores.url()
        let older = Stores.editableCurrentModel()
        older.entitiesByName["PaymentEntity"]?.properties.removeAll { $0.name == "website" }
        _ = try Stores.make(at: url, model: older)
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel())
        try FileManager.default.createDirectory(at: backup.pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        
        let stack = CoreDataStack(storeURL: url)
        
        #expect(stack.isReady)
        #expect(FileManager.default.fileExists(atPath: backup.lastURL.path(percentEncoded: false)))
    }
    
    @Test func successfulRetryReloadsStoresCreatedWhileTheStoreWasClosed() throws {
        let url = try Stores.url()
        let alien = Stores.editableCurrentModel()
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.attributeType = .integer64AttributeType
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.defaultValue = nil
        _ = try Stores.make(at: url, model: alien)
        
        let stack = CoreDataStack(storeURL: url)
        let categories = CategoryStore(stack: stack)
        let payments = PaymentStore(stack: stack)
        #expect(!stack.isReady)
        #expect(categories.categories.isEmpty)
        
        Stores.remove(url)
        try FileManager.default.removeItem(at: url.deletingLastPathComponent().appending(path: "StoreBackup"))
        _ = try Stores.make(at: url, model: Stores.model(.current))
        stack.load()
        
        #expect(stack.isReady)
        #expect(categories.categories.count == 1)
        #expect(try stack.count(of: PaymentEntity.self) == 1)
        _ = payments
    }
    
    @Test func olderSchemaIsBackedUpAndOpens() throws {
        let url = try Stores.url()
        let older = ModelVersion.allCases.count > 1 ? Stores.model(ModelVersion.allCases[0]) : Stores.editableCurrentModel()
        
        if ModelVersion.allCases.count == 1 {
            older.entitiesByName["PaymentEntity"]?.properties.removeAll { $0.name == "website" }
        }
        
        _ = try Stores.make(at: url, model: older)
        let stack = CoreDataStack(storeURL: url)
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel())
        
        #expect(stack.isReady)
        #expect(FileManager.default.fileExists(atPath: backup.lastURL.path(percentEncoded: false)))
        #expect(!FileManager.default.fileExists(atPath: backup.pendingURL.path(percentEncoded: false)))
        #expect(try Stores.count("PaymentEntity", in: stack) == 1)
    }
    
    @Test func currentStoreIsOpenedWithoutABackup() throws {
        let url = try Stores.url()
        _ = try Stores.make(at: url, model: Stores.model(.current))
        let stack = CoreDataStack(storeURL: url)
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel())
        
        #expect(stack.isReady)
        #expect(!FileManager.default.fileExists(atPath: backup.lastURL.deletingLastPathComponent().path(percentEncoded: false)))
    }
    
    @Test func incompatibleStoreFailsWithoutCrashAndKeepsItsData() throws {
        let url = try Stores.url()
        let alien = Stores.editableCurrentModel()
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.attributeType = .integer64AttributeType
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.defaultValue = nil
        _ = try Stores.make(at: url, model: alien)
        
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
}

extension StoreMigrationTests {
    @Test func copyLeftFromAFinishedMigrationNeverReplacesTheCurrentStore() throws {
        let url = try Stores.url()
        
        do {
            let stack = CoreDataStack(storeURL: url)
            #expect(try stack.count(of: PaymentEntity.self) == 0)
        }
        
        let older = try Stores.url()
        _ = try Stores.make(at: older, model: Stores.model(.current))
        let backup = StoreBackup(storeURL: url, model: NSManagedObjectModel(contentsOf: Stores.modelURL) ?? NSManagedObjectModel())
        try FileManager.default.createDirectory(at: backup.pendingURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: Stores.model(.current))
        try coordinator.replacePersistentStore(at: backup.pendingURL, withPersistentStoreFrom: older, type: .sqlite)
        
        let stack = CoreDataStack(storeURL: url)
        
        #expect(stack.isReady)
        #expect(try stack.count(of: PaymentEntity.self) == 0)
        #expect(!FileManager.default.fileExists(atPath: backup.pendingURL.path(percentEncoded: false)))
        #expect(FileManager.default.fileExists(atPath: backup.lastURL.path(percentEncoded: false)))
    }
}

@MainActor
struct DataUpgradeTests {
    @Test func freshStoreGetsPresetsOfEveryKindOnce() throws {
        let url = try Stores.url()
        _ = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        let reopened = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        let store = CategoryStore(stack: reopened)
        
        for kind in CategoryKind.allCases {
            #expect(store.categories(of: kind).compactMap(\.preset) == DefaultCategory.presets(for: kind))
        }
        
        let metadata = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: url)
        #expect(metadata[DataUpgrade.metadataKey] as? Int == DataUpgrade.allCases.last?.rawValue)
    }
    
    @Test func doneUpgradeIsNotRepeatedEvenIfTheUserDeletedEverything() throws {
        let url = try Stores.url()
        let stack = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        let store = CategoryStore(stack: stack)
        
        for category in store.categories {
            try store.delete(category)
        }
        
        let reopened = CoreDataStack(storeURL: url, upgrades: DataUpgrade.allCases)
        
        #expect(try reopened.count(of: CategoryEntity.self) == 0)
    }
    
    @Test func onlyKindsWithoutCategoriesAreSeeded() throws {
        let stack = CoreDataStack(storeURL: URL(filePath: "/dev/null"))
        _ = try CategoryStore(stack: stack).add(name: "Хобби", kind: .spending)
        
        try DataUpgrade.seedCategories.run(in: stack.context)
        try stack.save()
        let store = CategoryStore(stack: stack)
        
        #expect(store.categories(of: .spending).map(\.title) == ["Хобби"])
        
        for kind in CategoryKind.allCases where kind != .spending {
            #expect(store.categories(of: kind).compactMap(\.preset) == DefaultCategory.presets(for: kind))
        }
    }
    
    @Test func upgradesGoInARow() {
        #expect(DataUpgrade.allCases.map(\.rawValue) == Array(1...DataUpgrade.allCases.count))
    }
}
