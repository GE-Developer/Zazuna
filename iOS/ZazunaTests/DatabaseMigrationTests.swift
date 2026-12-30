//
//  DatabaseMigrationTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct DatabaseMigrationTests {
    nonisolated private static let released = [
        "ZazunaContainer": "zmZn6DNAyQKARarH2VoVF1eaeTfoe/TltbpJNVoSfi8="
    ]
    
    @Test(arguments: released.keys.sorted())
    func releasedModelIsNeverEdited(name: String) throws {
        let model = try #require(Stores.releasedModel(named: name))
        
        #expect(model.versionChecksum == Self.released[name], "A released model was edited: undo it and add a new model version (Database.md)")
    }
    
    @Test(arguments: released.keys.sorted())
    func storeOfAReleasedModelOpensWithAllItsData(name: String) throws {
        let url = try TestPlace.storeURL()
        let model = try #require(Stores.releasedModel(named: name))
        let rows = try Stores.make(at: url, model: model)
        
        let stack = CoreDataStack(storeURL: url)
        
        #expect(stack.isReady)
        #expect(try Stores.rows(of: model, in: stack.context) == rows)
    }
    
    @Test func storeMadeBeforeAFieldAndAnEntityExistedOpensWithAllItsData() throws {
        let url = try TestPlace.storeURL()
        let older = Stores.olderModel(withoutEntity: "BalanceEntity", attribute: "kind", of: "DebtEntity")
        let rows = try Stores.make(at: url, model: older)
        
        let stack = CoreDataStack(storeURL: url)
        let debt = try #require(stack.context.fetch(DebtEntity.fetchRequest()).first)
        
        #expect(stack.isReady)
        #expect(rows.count == CoreDataStack.model.entities.count - 1)
        #expect(try Stores.rows(of: older, in: stack.context) == rows)
        #expect(debt.kind == CoreDataStack.model.entitiesByName["DebtEntity"]?.attributesByName["kind"]?.defaultValue as? String)
        #expect(try stack.count(of: BalanceEntity.self) == 0)
        
        try stack.save {
            let record = BalanceEntity(context: stack.context)
            record.id = UUID()
        }
        #expect(try stack.count(of: BalanceEntity.self) == 1)
    }
}
