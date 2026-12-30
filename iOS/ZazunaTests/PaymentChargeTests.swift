//
//  PaymentChargeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
struct PaymentChargeTests {
    private let editor = PaymentEditor()
    
    private func charges(of id: UUID, in usage: Usage) throws -> [PaymentChargeEntity] {
        try #require(try usage.stack.first(PaymentEntity.self, id: id)).chargeEntities
    }
    
    private func queued(in usage: Usage) throws -> [SyncChangeEntity] {
        try SyncOutbox(context: usage.stack.context).all().filter { $0.recordType == SyncEntity.paymentCharge.rawValue }
    }
    
    @Test func markingADayStoresOneRecordWithAStableID() throws {
        let usage = try Usage()
        let payment = try usage.payment("Интернет", 1_000, kind: .expense, first: "2026-01-15")
        try usage.payments.setPaidAmount(1_200, on: Fixture.day("2026-10-15"), of: payment.id)
        try usage.payments.setPaidAmount(1_250, on: Fixture.day("2026-10-15"), of: payment.id)
        
        let reopened = try usage.reopened()
        let stored = try charges(of: payment.id, in: reopened)
        let charge = try #require(stored.first)
        
        #expect(stored.count == 1)
        #expect(charge.id == UUID.charge(payment: payment.id, day: "2026-10-15"))
        #expect(charge.billDay == "2026-10-15")
        #expect(charge.amount as Decimal? == Decimal(1_250))
        #expect(charge.currencyCode == "RUB")
        #expect(try #require(reopened.payments.payment(id: payment.id)).paidAmounts == ["2026-10-15": 1_250])
    }
    
    @Test func markingQueuesTheChargeForSync() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        
        let changes = try queued(in: usage)
        
        #expect(try SyncOutbox(context: usage.stack.context).all().first { $0.recordType == SyncEntity.payment.rawValue }?.revision == 1)
        #expect(changes.count == 1)
        #expect(changes.first?.recordID == UUID.charge(payment: payment.id, day: "2026-08-15"))
        #expect(changes.first?.kind == SyncChangeKind.insert.rawValue)
    }
    
    @Test func changingTheCurrencyDeletesTheCharges() throws {
        let usage = try Usage()
        let payment = try usage.payment("iCloud", 299, first: "2026-01-15")
        try usage.payments.setPaidAmount(349, on: Fixture.day("2026-10-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.currencyCode = "USD"
        try usage.payments.save(editor.edited(draft, amount: Decimal(string: "2.99"), from: initial))
        
        #expect(try charges(of: payment.id, in: usage).isEmpty)
        #expect(try queued(in: usage).count == 1)
        #expect(try queued(in: usage).allSatisfy { $0.kind == SyncChangeKind.delete.rawValue })
        #expect(try #require(usage.reopened().payments.payment(id: payment.id)).paidAmounts.isEmpty)
    }
    
    @Test func switchingTheKindKeepsTheCharges() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.kind = .expense
        try usage.payments.save(editor.edited(draft, amount: draft.amount, from: initial))
        
        let stored = try #require(usage.reopened().payments.payment(id: payment.id))
        
        #expect(stored.kind == .expense)
        #expect(stored.paidAmounts == ["2026-08-15": 450])
    }
    
    @Test func deletingAPaymentDeletesItsCharges() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        try usage.payments.setPaidAmount(500, on: Fixture.day("2026-09-15"), of: payment.id)
        try usage.payments.delete(payment)
        
        #expect(try usage.stack.count(of: PaymentChargeEntity.self) == 0)
        #expect(try queued(in: usage).count == 2)
        #expect(try queued(in: usage).allSatisfy { $0.kind == SyncChangeKind.delete.rawValue })
        #expect(try usage.reopened().stack.count(of: PaymentChargeEntity.self) == 0)
    }
    
    @Test func aLockedPaymentCannotBeMarked() throws {
        let usage = try Usage()
        _ = try usage.payment("Первая", 100, first: "2026-01-15", minutesAgo: 30)
        _ = try usage.payment("Вторая", 100, first: "2026-01-15", minutesAgo: 20)
        let locked = try usage.payment("Третья", 100, first: "2026-01-15", minutesAgo: 10)
        
        #expect(usage.payments.payment(id: locked.id) == nil)
        
        #expect(throws: StoreFailure.self) {
            try usage.payments.setPaidAmount(100, on: Fixture.day("2026-10-15"), of: locked.id)
        }
        #expect(try charges(of: locked.id, in: usage).isEmpty)
    }
    
    @Test func aStaleCopySavedLaterKeepsTheMarks() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        let stale = try #require(usage.payments.payment(id: payment.id))
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        
        var renamed = stale
        renamed.name = "Spotify Duo"
        try usage.payments.save(editor.edited(renamed, amount: renamed.amount, from: stale))
        
        let stored = try #require(usage.reopened().payments.payment(id: payment.id))
        
        #expect(stored.name == "Spotify Duo")
        #expect(stored.paidAmounts == ["2026-08-15": 450])
    }
    
    @Test func pausingKeepsTheMarks() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        
        var paused = try #require(usage.payments.payment(id: payment.id))
        paused.togglePause(today: Usage.today)
        paused.paidAmounts = [:]
        try usage.payments.save(paused)
        
        #expect(try #require(usage.reopened().payments.payment(id: payment.id)).paidAmounts == ["2026-08-15": 450])
    }
    
    @Test func movingTheFirstDateMovesTheRecordsToNewStableIDs() throws {
        let usage = try Usage()
        let payment = try usage.payment("Телефон", 600, kind: .expense, first: "2026-01-15")
        try usage.payments.setPaidAmount(650, on: Fixture.day("2026-09-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.firstBillDate = Fixture.day("2026-01-17")
        try usage.payments.save(editor.edited(draft, amount: draft.amount, from: initial))
        
        let ids = Set(try charges(of: payment.id, in: usage).compactMap(\.id))
        
        #expect(ids == [UUID.charge(payment: payment.id, day: "2026-09-17")])
        #expect(try #require(usage.reopened().payments.payment(id: payment.id)).paidAmounts == ["2026-09-17": 650])
    }
    
    @Test func aLongerCycleLeavesAPaidMarkInThePast() throws {
        let usage = try Usage()
        let payment = try usage.payment("iCloud", 20, first: "2026-01-15")
        try usage.payments.setPaidAmount(17, on: Fixture.day("2026-12-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.cycle = .yearly
        
        try usage.run(at: Fixture.moment("2026-12-22", 15)) {
            let edited = editor.edited(draft, amount: 150, from: initial)
            
            #expect(edited.paidAmounts == ["2026-12-15": 17])
            try usage.payments.save(edited)
        }
        
        let ids = try charges(of: payment.id, in: usage).compactMap(\.id)
        let stored = try #require(usage.reopened().payments.payment(id: payment.id))
        
        #expect(ids == [UUID.charge(payment: payment.id, day: "2026-12-15")])
        #expect(stored.paidAmounts == ["2026-12-15": 17])
        #expect(stored.price(on: Fixture.day("2027-01-15")) == 150)
    }
    
    @Test func movingTheDateWithinACycleStillCarriesAMarkAFewDaysAhead() throws {
        let usage = try Usage()
        let payment = try usage.payment("iCloud", 20, first: "2026-01-15")
        try usage.payments.setPaidAmount(17, on: Fixture.day("2026-12-15"), of: payment.id)
        
        var draft = try #require(usage.payments.payment(id: payment.id))
        let initial = draft
        draft.firstBillDate = Fixture.day("2026-01-25")
        try usage.run(at: Fixture.moment("2026-12-22", 15)) {
            try usage.payments.save(editor.edited(draft, amount: draft.amount, from: initial))
        }
        
        #expect(try #require(usage.reopened().payments.payment(id: payment.id)).paidAmounts == ["2026-12-25": 17])
    }
    
    @Test func aChargeInAnotherCurrencyCountsAsUnmarkedUntilMarkedAgain() throws {
        let usage = try Usage()
        let payment = try usage.payment("Spotify", 500, first: "2026-01-15")
        try usage.payments.setPaidAmount(450, on: Fixture.day("2026-08-15"), of: payment.id)
        try #require(try charges(of: payment.id, in: usage).first).currencyCode = "USD"
        try usage.stack.save()
        usage.payments.refresh()
        
        #expect(try #require(usage.payments.payment(id: payment.id)).paidAmounts.isEmpty)
        
        try usage.payments.setPaidAmount(480, on: Fixture.day("2026-08-15"), of: payment.id)
        let fixed = try charges(of: payment.id, in: usage)
        
        #expect(fixed.count == 1)
        #expect(fixed.first?.currencyCode == "RUB")
        #expect(fixed.first?.amount as Decimal? == Decimal(480))
    }
}
