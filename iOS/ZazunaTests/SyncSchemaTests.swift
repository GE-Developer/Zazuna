//
//  SyncSchemaTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct SyncSchemaTests {
    private let stack = memoryStack()
    private let parents: Set<SyncEntity> = [.category, .incomePlan, .goal, .asset, .debt, .payment, .spend, .chat]
    private let money = ["amount": "money", "currencyCode": "money"]
    
    private var unitOf: [SyncEntity: [String: String]] {
        [
            .category: [:],
            .incomePlan: ["amount": "money", "currencyCode": "money", "goalSplits": "money"],
            .goal: ["target": "target", "currencyCode": "target"],
            .asset: money,
            .debt: money,
            .payment: money,
            .paymentCharge: money,
            .spend: ["amount": "money", "currencyCode": "money", "baseAmount": "money", "baseCode": "money", "plan": "planned", "planDay": "planned", "planAmount": "planned"],
            .goalMove: ["amount": "money", "currencyCode": "money", "goalAmount": "money", "goalCode": "money"],
            .assetEntry: ["amount": "money", "currencyCode": "money", "assetAmount": "money", "assetCode": "money"],
            .debtPayment: money,
            .balance: money,
            .chat: [:],
            .chatMessage: [:]
        ]
    }
    
    private func description(of entity: SyncEntity) throws -> NSEntityDescription {
        try #require(NSEntityDescription.entity(forEntityName: entity.entityName, in: stack.context))
    }
    
    @Test(arguments: SyncEntity.allCases)
    func schemaFollowsTheModel(entity: SyncEntity) throws {
        let description = try description(of: entity)
        let schema = SyncSchema.of(description, as: entity)
        let toOne = description.relationshipsByName.filter { !$0.value.isToMany }
        
        #expect(Set(schema.attributes.keys) == Set(description.attributesByName.keys).subtracting(["id"]))
        #expect(Set(schema.toOne.keys) == Set(toOne.keys))
        #expect(schema.isParent == parents.contains(entity))
    }
    
    @Test(arguments: SyncEntity.allCases)
    func unitOfInvertsTheUnitsTable(entity: SyncEntity) throws {
        let schema = SyncSchema.of(try description(of: entity), as: entity)
        
        #expect(schema.unitOf == unitOf[entity])
    }
    
    @Test func entityNamesRoundTrip() {
        for entity in SyncEntity.allCases {
            #expect(SyncEntity(entityName: entity.entityName) == entity)
        }
        
        #expect(SyncEntity(entityName: "SyncChangeEntity") == nil)
    }
    
    @Test func rankFollowsTheOrderOfAllCases() {
        #expect(SyncEntity.allCases.map(\.rank) == Array(SyncEntity.allCases.indices))
    }
    
    @Test func chatKindsComeLastAndTravelInTheirOwnStream() {
        #expect(SyncEntity.allCases.suffix(2) == [.chat, .chatMessage])
        #expect(SyncEntity.allCases.filter { !$0.isRecord } == [.chat, .chatMessage])
        #expect(SyncEntity.allCases.filter { $0.stream == .chats } == [.chat, .chatMessage])
        #expect(SyncEntity.chat.rank < SyncEntity.chatMessage.rank)
    }
    
    @Test func messageNeedsItsChatToBeApplied() throws {
        let description = try description(of: .chatMessage)
        let payload: [String: SyncValue] = ["chatID": .string(UUID().uuidString.lowercased()), "order": .int(0)]
        let links = SyncCodec().links(in: payload, of: description, as: .chatMessage)
        
        #expect(links.map(\.property) == ["chat"])
        #expect(links.map(\.type) == [SyncEntity.chat.rawValue])
        #expect(links.allSatisfy { $0.isRequired })
    }
}
