//
//  SyncSchema.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
struct SyncSchema {
    private static var cache: [ObjectIdentifier: (description: NSEntityDescription, schema: SyncSchema)] = [:]
    
    let attributes: [String: NSAttributeDescription]
    let toOne: [String: NSRelationshipDescription]
    let unitOf: [String: String]
    let isParent: Bool
    
    static func of(_ description: NSEntityDescription, as entity: SyncEntity) -> SyncSchema {
        let key = ObjectIdentifier(description)
        if let cached = cache[key] { return cached.schema }
        
        let relationships = description.relationshipsByName
        let schema = SyncSchema(
            attributes: description.attributesByName.filter { $0.key != "id" },
            toOne: relationships.filter { !$0.value.isToMany },
            unitOf: Dictionary(uniqueKeysWithValues: entity.units.flatMap { unit, members in members.map { ($0, unit) } }),
            isParent: relationships.values.contains { $0.isToMany }
        )
        cache[key] = (description: description, schema: schema)
        return schema
    }
}
