//
//  SyncContractTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct SyncContractTests {
    private let firstPull = """
    {"more": false, "rows": [], "epoch": 0, "reset": false, "settings": {"data": {}, "name": null, "email": "contract-check@test.invalid", "epoch": 0, "categories": {}, "updated_at": "2026-12-06T22:09:59.400636+00:00", "base_currency": null, "entry_currency": null}}
    """
    
    private let push = """
    {"epoch": 0, "reset": false, "results": [{"i": 1, "seq": 425, "status": "applied"}, {"i": 2, "status": "missing"}], "rejected": ["categories.bad-id"], "settings": {"data": {"theme": "dark"}, "name": "Mike", "email": "contract-check@test.invalid", "epoch": 0, "categories": {"2b8e4f61-7c3a-4d95-8e20-5a1f9c6d3b47": {"kind": "expense", "sortOrder": 3, "customName": "Streaming"}}, "updated_at": "2026-12-06T22:09:59.415288+00:00", "base_currency": "USD", "entry_currency": null}}
    """
    
    private let secondPull = """
    {"more": false, "rows": [{"id": "6f1c2a9e-0d4b-4c8e-9a51-3b7d2e8f1a10", "seq": 425, "data": {"kind": "subscription", "name": "Netflix", "money": {"amount": 9.99, "currencyCode": "USD"}}, "entity": "payment", "stamps": {"kind": 1000, "name": 1000, "money": 1000}, "deleted": false, "deleted_stamp": null}], "epoch": 0, "reset": false, "settings": null}
    """
    
    private let pullAfterWipe = """
    {"more": false, "rows": [], "epoch": 1, "reset": true, "settings": null}
    """
    
    private func decode<Value: Decodable>(_ type: Value.Type, _ text: String) throws -> Value {
        try JSONDecoder().decode(type, from: Data(text.utf8))
    }
    
    @Test func firstPullCarriesTheSettingsRow() throws {
        let page = try decode(SyncPage.self, firstPull)
        let settings = try #require(page.settings)
        
        #expect(page.epoch == 0)
        #expect(!page.reset)
        #expect(!page.more)
        #expect(page.rows.isEmpty)
        #expect(settings.updatedAt == "2026-12-06T22:09:59.400636+00:00")
        #expect(settings.name == nil)
        #expect(settings.baseCurrency == nil)
        #expect(settings.categories.isEmpty)
        #expect(settings.fields[SyncSettingsField.name] == .null)
        #expect(settings.fields[SyncSettingsField.baseCurrency] == nil)
    }
    
    @Test func pushAnswerCarriesResultsRejectedKeysAndSettings() throws {
        let response = try decode(SyncPushResponse.self, push)
        let settings = try #require(response.settings)
        let category = try #require(settings.categories["2b8e4f61-7c3a-4d95-8e20-5a1f9c6d3b47"]?.object)
        
        #expect(response.results.map(\.index) == [1, 2])
        #expect(response.results.map(\.status) == [.applied, .missing])
        #expect(response.results.first?.seq == 425)
        #expect(response.results.first?.payload == nil)
        #expect(response.rejected == [SyncSettingsField.categoriesPrefix + "bad-id"])
        #expect(settings.fields[SyncSettingsField.name] == .string("Mike"))
        #expect(settings.fields[SyncSettingsField.baseCurrency] == .string("USD"))
        #expect(settings.fields[SyncSettingsField.dataPrefix + "theme"] == .string("dark"))
        #expect(category["customName"] == .string("Streaming"))
        #expect(category["sortOrder"]?.int == 3)
    }
    
    @Test func pulledRowKeepsItsDataStampsAndSeq() throws {
        let page = try decode(SyncPage.self, secondPull)
        let row = try #require(page.rows.first)
        let money = try #require(row.payload["money"]?.object)
        
        #expect(page.settings == nil)
        #expect(row.entity == SyncEntity.payment.rawValue)
        #expect(row.id == UUID(uuidString: "6f1c2a9e-0d4b-4c8e-9a51-3b7d2e8f1a10"))
        #expect(row.seq == 425)
        #expect(!row.deleted)
        #expect(row.deletedStamp == nil)
        #expect(row.stamps == ["kind": 1000, "name": 1000, "money": 1000])
        #expect(row.payload["name"] == .string("Netflix"))
        #expect(money["amount"]?.number == 9.99)
        #expect(money["currencyCode"] == .string("USD"))
    }
    
    @Test func pullAfterAWipeAsksForAReset() throws {
        let page = try decode(SyncPage.self, pullAfterWipe)
        
        #expect(page.reset)
        #expect(page.epoch == 1)
        #expect(page.rows.isEmpty)
    }
    
    @Test func changesAreSentWithTheKeysTheServerReads() throws {
        let change = SyncChange(
            entity: SyncEntity.payment.rawValue,
            id: UUID(),
            kind: .insert,
            stamp: 1000,
            fields: ["name": .string("Netflix"), "money": .object(["amount": .double(9.99)])],
            stamps: ["name": 1000, "money": 1000]
        )
        let data = try JSONEncoder().encode(change)
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        
        #expect(Set(object.keys) == ["entity", "id", "kind", "stamp", "fields", "stamps"])
        #expect(object["kind"] as? String == "insert")
        #expect(object["entity"] as? String == "payment")
        #expect(UUID(uuidString: object["id"] as? String ?? "") == change.id)
    }
}
