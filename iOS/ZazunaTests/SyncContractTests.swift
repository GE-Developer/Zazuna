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
    
    private let balancePull = """
    {"more": false, "rows": [{"id": "3f9c1b7e-2a4d-4e8b-9c61-5d0a7e2f4b18", "seq": 431, "data": {"day": "2026-12-14", "money": {"amount": "-1250.5", "currencyCode": "GEL"}, "createdAt": 1797244920000}, "entity": "balance", "stamps": {"day": 1000, "money": 1000, "createdAt": 1000}, "deleted": false, "deleted_stamp": null}], "epoch": 0, "reset": false, "settings": null}
    """
    
    private let shiftPull = """
    {"more": false, "rows": [{"id": "8d2f0c4a-6b1e-4f37-a5d9-2c7e1b9f0a63", "seq": 432, "data": {"day": "2026-12-14", "money": {"amount": "-799", "currencyCode": "RUB"}, "createdAt": 1797244921000, "deletedItem": "3f1c9a52-7b4e-4d21-9e8a-6c0b2d7f4a19"}, "entity": "balance", "stamps": {"day": 1000, "money": 1000, "createdAt": 1000, "deletedItem": 1000}, "deleted": false, "deleted_stamp": null}], "epoch": 0, "reset": false, "settings": null}
    """
    
    private let keptReceiptPull = """
    {"more": false, "rows": [{"id": "5c7e2b19-8a3d-4f60-b1e4-9d2a6f0c8e37", "seq": 433, "data": {"day": "2026-11-08", "kind": "income", "money": {"amount": "90000", "baseCode": "RUB", "baseAmount": "90000", "currencyCode": "RUB"}, "planned": {"plan": null, "planDay": null, "planAmount": null}, "createdAt": 1794128400000, "keptPlanDay": "2026-11-05"}, "entity": "spend", "stamps": {"day": 1000, "kind": 1000, "money": 1000, "planned": 1000, "createdAt": 1000, "keptPlanDay": 1000}, "deleted": false, "deleted_stamp": null}], "epoch": 0, "reset": false, "settings": null}
    """
    
    private let importedPull = """
    {"more": false, "rows": [{"id": "9b2e4c61-3f8a-4d17-8e05-1c6a7d3b2f94", "seq": 434, "data": {"day": "2026-12-10", "kind": "spending", "money": {"amount": "300", "baseCode": "RUB", "baseAmount": "300", "currencyCode": "RUB"}, "planned": {"plan": null, "planDay": null, "planAmount": null}, "createdAt": 1797244920000, "importDay": "2026-12-14"}, "entity": "spend", "stamps": {"day": 1000, "kind": 1000, "money": 1000, "planned": 1000, "createdAt": 1000, "importDay": 1000}, "deleted": false, "deleted_stamp": null}, {"id": "2d7f1a83-6c4e-4b90-a2d5-8e3f0b6c1a47", "seq": 435, "data": {"kind": "subscription", "name": "Netflix", "money": {"amount": "799", "currencyCode": "RUB"}, "cycle": "monthly", "firstBillDay": "2026-12-20", "createdAt": 1797244920000, "importDay": "2026-12-14"}, "entity": "payment", "stamps": {"kind": 1000, "name": 1000, "money": 1000, "cycle": 1000, "firstBillDay": 1000, "createdAt": 1000, "importDay": 1000}, "deleted": false, "deleted_stamp": null}], "epoch": 0, "reset": false, "settings": null}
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
        #expect(category["sortOrder"] == .int(3))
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
    
    @MainActor
    @Test func pulledBalanceRowAppliesItsSignedAmountAndMoment() throws {
        let page = try decode(SyncPage.self, balancePull)
        let row = try #require(page.rows.first)
        let stack = memoryStack()
        
        try SyncApplier(context: stack.context).apply(page.rows)
        try stack.save(mode: .remote(deleted: []))
        
        let record = try #require(BalanceStore(stack: stack).record(id: row.id))
        
        #expect(row.entity == SyncEntity.balance.rawValue)
        #expect(record.amount == Decimal(string: "-1250.5"))
        #expect(record.currencyCode == "GEL")
        #expect(record.day == Fixture.day("2026-12-14"))
        #expect(record.createdAt == Date(timeIntervalSince1970: 1_797_244_920))
        #expect(stack.pendingChanges() == 0)
    }
    
    @MainActor
    @Test func pulledShiftRowStaysOutOfTheHistory() throws {
        let page = try decode(SyncPage.self, shiftPull)
        let row = try #require(page.rows.first)
        let stack = memoryStack()
        
        try SyncApplier(context: stack.context).apply(page.rows)
        try stack.save(mode: .remote(deleted: []))
        
        let store = BalanceStore(stack: stack)
        let shift = try #require(store.shifts.first)
        
        #expect(store.records.isEmpty)
        #expect(!store.hasRecords)
        #expect(store.shifts.count == 1)
        #expect(shift.item == UUID(uuidString: "3f1c9a52-7b4e-4d21-9e8a-6c0b2d7f4a19"))
        #expect(shift.record.id == row.id)
        #expect(shift.record.amount == Decimal(-799))
        #expect(shift.record.currencyCode == "RUB")
        #expect(shift.record.day == Fixture.day("2026-12-14"))
        #expect(shift.record.createdAt == Date(timeIntervalSince1970: 1_797_244_921))
        #expect(stack.pendingChanges() == 0)
    }
    
    @MainActor
    @Test func pulledReceiptKeepsItsPlanDayAfterItsPlanIsGone() throws {
        let page = try decode(SyncPage.self, keptReceiptPull)
        let row = try #require(page.rows.first)
        let stack = memoryStack()
        
        try SyncApplier(context: stack.context).apply(page.rows)
        try stack.save(mode: .remote(deleted: []))
        
        let income = try #require(SpendStore(stack: stack, kind: .income).spend(id: row.id))
        
        #expect(income.planID == nil)
        #expect(income.planDay == nil)
        #expect(income.keptPlanDay == "2026-11-05")
        #expect(income.amount == Decimal(90_000))
        #expect(BalanceCalculator(calendar: Fixture.calendar).effectiveDay(of: income) == "2026-11-05")
        #expect(stack.pendingChanges() == 0)
    }
    
    @MainActor
    @Test func pulledImportedRecordsKeepTheirImportDay() throws {
        let page = try decode(SyncPage.self, importedPull)
        let stack = memoryStack()
        
        try SyncApplier(context: stack.context).apply(page.rows)
        try stack.save(mode: .remote(deleted: []))
        
        let spend = try #require(SpendStore(stack: stack).spend(id: page.rows[0].id))
        let payment = try #require(PaymentStore(stack: stack, purchases: Fixture.purchases()).payment(id: page.rows[1].id))
        
        #expect(spend.importDay == "2026-12-14")
        #expect(payment.importDay == "2026-12-14")
        #expect(payment.firstBillDate == Fixture.day("2026-12-20"))
        #expect(stack.pendingChanges() == 0)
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
