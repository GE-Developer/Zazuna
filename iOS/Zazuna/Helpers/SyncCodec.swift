//
//  SyncCodec.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreData

@MainActor
struct SyncCodec {
    struct Link {
        let property: String
        let type: String
        let id: UUID
        let isRequired: Bool
    }
    
    private let locale = Locale(identifier: "en_US_POSIX")
    private let daySeparator: Character = ";"
    private let keySeparator: Character = "."
    private let idKey = "id"
    private let linkSuffix = "ID"
    private let millisecond: TimeInterval = 0.001
    
    func allKeys(of object: NSManagedObject, as entity: SyncEntity) -> Set<String> {
        var keys = Set(entity.units.keys)
        
        for name in attributes(of: object).keys where unit(of: name, in: entity) == nil {
            if entity.daySets.contains(name) {
                keys.formUnion(mapKeys(of: name, in: object).map { fieldKey(name, $0) })
            } else {
                keys.insert(name)
            }
        }
        
        for name in toOne(of: object).keys where unit(of: name, in: entity) == nil {
            keys.insert(name + linkSuffix)
        }
        
        return keys
    }
    
    func changedKeys(of object: NSManagedObject, as entity: SyncEntity) -> Set<String> {
        let changed = Array(object.changedValues().keys)
        let committed = object.committedValues(forKeys: changed)
        let attributes = attributes(of: object)
        let relationships = toOne(of: object)
        var keys: Set<String> = []
        
        for name in changed {
            let old = committed[name].flatMap { $0 is NSNull ? nil : $0 }
            let new = object.value(forKey: name)
            
            if relationships[name] != nil {
                let oldTarget = old as? NSManagedObject
                let newTarget = new as? NSManagedObject
                guard oldTarget?.objectID != newTarget?.objectID else { continue }
                keys.insert(unit(of: name, in: entity) ?? name + linkSuffix)
            } else if attributes[name] != nil, name != idKey {
                guard !isSame(old, new) else { continue }
                
                if entity.daySets.contains(name) {
                    let before = map(old as? String)
                    let after = map(new as? String)
                    let changedKeys = Set(before.keys).union(after.keys).filter { before[$0] != after[$0] }
                    keys.formUnion(changedKeys.map { fieldKey(name, $0) })
                } else {
                    keys.insert(unit(of: name, in: entity) ?? name)
                }
            }
        }
        
        return keys
    }
    
    func value(of key: String, in object: NSManagedObject, as entity: SyncEntity) -> SyncValue {
        if let members = entity.units[key] {
            return .object(Dictionary(uniqueKeysWithValues: members.map { ($0, propertyValue($0, in: object)) }))
        }
        
        if let (name, mapKey) = split(key, in: entity) {
            let values = map(object.value(forKey: name) as? String)
            return values[mapKey] ?? .null
        }
        
        if key.hasSuffix(linkSuffix), toOne(of: object)[String(key.dropLast(linkSuffix.count))] != nil {
            return propertyValue(String(key.dropLast(linkSuffix.count)), in: object)
        }
        
        return propertyValue(key, in: object)
    }
    
    func links(in payload: [String: SyncValue], of description: NSEntityDescription, as entity: SyncEntity) -> [Link] {
        var links: [Link] = []
        
        for (name, relationship) in description.relationshipsByName where !relationship.isToMany {
            let value: SyncValue?
            
            if let unitKey = unit(of: name, in: entity) {
                value = payload[unitKey]?.object?[name]
            } else {
                value = payload[name + linkSuffix]
            }
            
            guard
                let text = value?.string,
                let id = UUID(uuidString: text),
                let target = relationship.destinationEntity?.name.flatMap(SyncEntity.init(entityName:))
            else { continue }
            
            let isRequired = relationship.inverseRelationship?.deleteRule == .cascadeDeleteRule
            links.append(Link(property: name, type: target.rawValue, id: id, isRequired: isRequired))
        }
        
        return links
    }
    
    func apply(
        _ value: SyncValue,
        to key: String,
        of object: NSManagedObject,
        as entity: SyncEntity,
        resolve: (String, UUID) -> NSManagedObject?
    ) {
        if let members = entity.units[key] {
            let values = value.object ?? [:]
            for member in members {
                setProperty(member, to: values[member] ?? .null, in: object, resolve: resolve)
            }
            return
        }
        
        if let (name, mapKey) = split(key, in: entity) {
            var values = map(object.value(forKey: name) as? String)
            values[mapKey] = value == .null || value == .bool(false) ? nil : .bool(true)
            let text = encode(values)
            setIfChanged(text.isEmpty ? nil : text, forKey: name, in: object)
            return
        }
        
        if key.hasSuffix(linkSuffix), toOne(of: object)[String(key.dropLast(linkSuffix.count))] != nil {
            setProperty(String(key.dropLast(linkSuffix.count)), to: value, in: object, resolve: resolve)
            return
        }
        
        guard attributes(of: object)[key] != nil, key != idKey else { return }
        setProperty(key, to: value, in: object, resolve: resolve)
    }
    
    func relink(_ property: String, to target: NSManagedObject?, in object: NSManagedObject) {
        guard (object.value(forKey: property) as? NSManagedObject)?.objectID != target?.objectID else { return }
        object.setValue(target, forKey: property)
    }
    
    private func attributes(of object: NSManagedObject) -> [String: NSAttributeDescription] {
        object.entity.attributesByName.filter { $0.key != idKey }
    }
    
    private func toOne(of object: NSManagedObject) -> [String: NSRelationshipDescription] {
        object.entity.relationshipsByName.filter { !$0.value.isToMany }
    }
    
    private func unit(of name: String, in entity: SyncEntity) -> String? {
        entity.units.first { $0.value.contains(name) }?.key
    }
    
    private func fieldKey(_ name: String, _ mapKey: String) -> String {
        "\(name)\(keySeparator)\(mapKey)"
    }
    
    private func split(_ key: String, in entity: SyncEntity) -> (String, String)? {
        guard let index = key.firstIndex(of: keySeparator) else { return nil }
        let name = String(key[..<index])
        guard entity.daySets.contains(name) else { return nil }
        return (name, String(key[key.index(after: index)...]))
    }
    
    private func mapKeys(of name: String, in object: NSManagedObject) -> [String] {
        Array(map(object.value(forKey: name) as? String).keys)
    }
    
    private func map(_ text: String?) -> [String: SyncValue] {
        guard let text, !text.isEmpty else { return [:] }
        return Dictionary(text.split(separator: daySeparator).map { (String($0), SyncValue.bool(true)) }) { first, _ in first }
    }
    
    private func encode(_ values: [String: SyncValue]) -> String {
        values.keys.sorted().joined(separator: String(daySeparator))
    }
    
    private func propertyValue(_ name: String, in object: NSManagedObject) -> SyncValue {
        let value = object.value(forKey: name)
        
        if toOne(of: object)[name] != nil {
            guard let target = value as? NSManagedObject, let id = target.value(forKey: idKey) as? UUID else { return .null }
            return .string(id.uuidString.lowercased())
        }
        
        guard let attribute = attributes(of: object)[name], let value else { return .null }
        
        switch attribute.attributeType {
        case .stringAttributeType:
            return (value as? String).map(SyncValue.string) ?? .null
        case .decimalAttributeType:
            return (value as? NSDecimalNumber).map { .string(($0 as Decimal).description) } ?? .null
        case .dateAttributeType:
            return (value as? Date).map { .int(Int64(($0.timeIntervalSince1970 * 1000).rounded())) } ?? .null
        case .booleanAttributeType:
            return (value as? NSNumber).map { .bool($0.boolValue) } ?? .null
        case .integer16AttributeType, .integer32AttributeType, .integer64AttributeType:
            return (value as? NSNumber).map { .int($0.int64Value) } ?? .null
        case .UUIDAttributeType:
            return (value as? UUID).map { .string($0.uuidString.lowercased()) } ?? .null
        default:
            return .null
        }
    }
    
    private func setProperty(
        _ name: String,
        to value: SyncValue,
        in object: NSManagedObject,
        resolve: (String, UUID) -> NSManagedObject?
    ) {
        if let relationship = toOne(of: object)[name] {
            let target = value.string
                .flatMap(UUID.init(uuidString:))
                .flatMap { id in
                    relationship.destinationEntity?.name
                        .flatMap(SyncEntity.init(entityName:))
                        .flatMap { resolve($0.rawValue, id) }
                }
            relink(name, to: target, in: object)
            return
        }
        
        guard let attribute = attributes(of: object)[name] else { return }
        
        let decoded: Any?
        switch (attribute.attributeType, value) {
        case (.stringAttributeType, .string(let text)):
            decoded = text
        case (.decimalAttributeType, .string(let text)):
            decoded = Decimal(string: text, locale: locale).map { NSDecimalNumber(decimal: $0) }
        case (.dateAttributeType, .int(let millis)):
            decoded = Date(timeIntervalSince1970: TimeInterval(millis) / 1000)
        case (.booleanAttributeType, .bool(let flag)):
            decoded = NSNumber(value: flag)
        case (.integer16AttributeType, .int(let number)), (.integer32AttributeType, .int(let number)), (.integer64AttributeType, .int(let number)):
            decoded = NSNumber(value: number)
        case (.UUIDAttributeType, .string(let text)):
            decoded = UUID(uuidString: text)
        case (_, .null):
            decoded = nil
        default:
            return
        }
        
        setIfChanged(decoded, forKey: name, in: object)
    }
    
    private func setIfChanged(_ value: Any?, forKey key: String, in object: NSManagedObject) {
        guard !isSame(object.value(forKey: key), value) else { return }
        object.setValue(value, forKey: key)
    }
    
    private func isSame(_ lhs: Any?, _ rhs: Any?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            true
        case let (lhs as Date, rhs as Date):
            abs(lhs.timeIntervalSince(rhs)) < millisecond
        case let (lhs as NSObject, rhs as NSObject):
            lhs.isEqual(rhs)
        default:
            false
        }
    }
}
