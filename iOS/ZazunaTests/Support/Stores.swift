//
//  Stores.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation

@MainActor
enum Stores {
    typealias Rows = [String: [NSDictionary]]
    
    static func releasedModel(named name: String) -> NSManagedObjectModel? {
        Catalog.bundle.url(forResource: name, withExtension: "mom", subdirectory: "ZazunaContainer.momd").flatMap { NSManagedObjectModel(contentsOf: $0) }
    }
    
    static func alienModel() -> NSManagedObjectModel {
        let alien = plainModel()
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.attributeType = .integer64AttributeType
        alien.entitiesByName["SpendEntity"]?.attributesByName["note"]?.defaultValue = nil
        return alien
    }
    
    static func olderModel(withoutEntity entity: String, attribute: String, of owner: String) -> NSManagedObjectModel {
        let older = plainModel()
        older.entities.removeAll { $0.name == entity }
        older.entitiesByName[owner]?.properties.removeAll { $0.name == attribute }
        return older
    }
    
    @discardableResult
    static func make(at url: URL, model: NSManagedObjectModel) throws -> Rows {
        let coordinator = NSPersistentStoreCoordinator(managedObjectModel: model)
        _ = try coordinator.addPersistentStore(type: .sqlite, at: url)
        let context = NSManagedObjectContext(.mainQueue)
        context.persistentStoreCoordinator = coordinator
        
        let made = model.entities.map { entity in
            let row = NSManagedObject(entity: entity, insertInto: context)
            entity.attributesByName.values.forEach { row.setValue(sample(of: $0), forKey: $0.name) }
            return (name: entity.name, row: row)
        }
        for item in made {
            for relation in parents(of: item.row.entity) {
                item.row.setValue(made.first { $0.name == relation.destinationEntity?.name }?.row, forKey: relation.name)
            }
        }
        
        try context.save()
        let saved = try rows(of: model, in: context)
        try coordinator.remove(coordinator.persistentStores[0])
        return saved
    }
    
    static func rows(of model: NSManagedObjectModel, in context: NSManagedObjectContext) throws -> Rows {
        var rows: Rows = [:]
        for entity in model.entities {
            let name = entity.name ?? ""
            rows[name] = try context.fetch(NSFetchRequest<NSManagedObject>(entityName: name)).map { row in
                var values = row.dictionaryWithValues(forKeys: Array(entity.attributesByName.keys))
                parents(of: entity).forEach { values[$0.name] = row.value(forKeyPath: $0.name + ".id") }
                return values as NSDictionary
            }
        }
        return rows
    }
    
    static func remove(_ url: URL) {
        for suffix in ["", "-wal", "-shm"] {
            try? FileManager.default.removeItem(at: URL(filePath: url.path(percentEncoded: false) + suffix))
        }
    }
    
    private static func plainModel() -> NSManagedObjectModel {
        let model = (CoreDataStack.model.copy() as? NSManagedObjectModel) ?? NSManagedObjectModel()
        model.entities.forEach { $0.managedObjectClassName = NSStringFromClass(NSManagedObject.self) }
        return model
    }
    
    private static func parents(of entity: NSEntityDescription) -> [NSRelationshipDescription] {
        entity.relationshipsByName.values.filter { !$0.isToMany }
    }
    
    private static func sample(of attribute: NSAttributeDescription) -> Any? {
        switch attribute.attributeType {
        case .stringAttributeType: attribute.name.lowercased().contains("day") ? "2026-11-28" : "Sample"
        case .decimalAttributeType: NSDecimalNumber(string: "1234.5")
        case .dateAttributeType: Date(timeIntervalSince1970: 1_790_000_000)
        case .booleanAttributeType: true
        case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType: 3
        case .binaryDataAttributeType: Data("Sample".utf8)
        case .UUIDAttributeType: UUID()
        default: nil
        }
    }
}
