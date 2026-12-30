//
//  TimeZoneChangeTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TimeZoneChangeTests {
    private let center = NotificationCenter()
    
    @Test func assetsAreReadAgainAfterATimeZoneChange() throws {
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let store = AssetStore(stack: stack, purchases: Fixture.purchases())
        let asset = Asset(name: "Вклад", amount: 1_000, currencyCode: "RUB", category: .deposits)
        try store.save(asset)
        let entity = try #require(try stack.first(AssetEntity.self, id: asset.id))
        entity.name = "Счёт"
        try stack.save()
        
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.asset(id: asset.id)?.name == "Счёт")
    }
    
    @Test func timeZoneChangeIsAnnouncedAfterTheStoresAreRead() throws {
        let timeZone = TimeZoneObserver(center: center)
        let stack = memoryStack(timeZone: timeZone)
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let payment = Fixture.payment(name: "Netflix")
        let names = Recorder<String?>()
        try store.save(payment)
        try #require(try stack.first(PaymentEntity.self, id: payment.id)).name = "Spotify"
        try stack.save()
        
        withObservationTracking {
            _ = timeZone.revision
        } onChange: {
            MainActor.assumeIsolated { names.append(store.payment(id: payment.id)?.name) }
        }
        
        #expect(store.payment(id: payment.id)?.name == "Netflix")
        
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(timeZone.revision == 1)
        #expect(names.values == ["Spotify"])
    }
    
    @Test func plansAreReadAgainAfterATimeZoneChange() throws {
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let store = IncomePlanStore(stack: stack, incomes: SpendStore(stack: stack, kind: .income))
        let plan = Fixture.plan(first: "2026-09-05")
        try store.save(plan)
        let entity = try #require(try stack.first(IncomePlanEntity.self, id: plan.id))
        entity.firstDay = "2026-09-06"
        try stack.save()
        
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.plan(id: plan.id)?.firstDate == Fixture.day("2026-09-06"))
    }
    
    @Test func paymentsAreReadAgainAfterATimeZoneChange() throws {
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        let payment = Fixture.payment(first: "2026-01-15")
        try store.save(payment)
        let entity = try #require(try stack.first(PaymentEntity.self, id: payment.id))
        entity.firstBillDay = "2026-01-16"
        try stack.save()
        
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(store.payment(id: payment.id)?.firstBillDate == Fixture.day("2026-01-16"))
    }
    
    @Test func ledgerReadsItsDaysAgainAfterATimeZoneChangeLikeTheSpendJournal() throws {
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let spends = SpendStore(stack: stack)
        let assets = AssetStore(stack: stack, purchases: Fixture.purchases())
        let entries = AssetEntryStore(stack: stack, assetStore: assets)
        let asset = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try assets.save(asset)
        try entries.save(Fixture.entry(.expense, 1, on: "2026-11-01", assetID: asset.id))
        try spends.save(Fixture.record(.spending, 1, on: "2026-11-01"))
        _ = entries.entries(of: asset.id)
        _ = spends.spends(inMonthOf: Fixture.day("2026-11-01"))
        let spendRevision = spends.revision
        let entryRevision = entries.revision
        
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        
        #expect(spends.revision > spendRevision)
        #expect(entries.revision > entryRevision)
    }
    
    @Test(.enabled(if: ProcessInfo.processInfo.environment["QA_TZ"] != nil))
    func paymentSavedAfterFlyingWestKeepsItsDays() throws {
        let home = getenv("TZ").map { String(cString: $0) }
        defer { setTimeZone(home) }
        
        setTimeZone("Europe/Moscow")
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let first = try #require(Calendar.zazuna.date(fromDay: "2026-01-15"))
        try PaymentStore(stack: stack, purchases: Fixture.purchases()).save(Payment(name: "Netflix", amount: 100, currencyCode: "RUB", firstBillDate: first))
        let store = PaymentStore(stack: stack, purchases: Fixture.purchases())
        
        setTimeZone("America/New_York")
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect(Calendar.zazuna.timeZone.identifier == "America/New_York")
        var loaded = try #require(store.payments.first)
        
        #expect(Calendar.zazuna.dayString(from: loaded.firstBillDate) == "2026-01-15")
        
        loaded.togglePause(today: .now)
        try store.save(loaded)
        let reloaded = try #require(PaymentStore(stack: stack, purchases: Fixture.purchases()).payments.first)
        
        #expect(Calendar.zazuna.dayString(from: reloaded.firstBillDate) == "2026-01-15")
    }
    
    @Test(.enabled(if: ProcessInfo.processInfo.environment["QA_TZ"] != nil))
    func monthsKeepTheirRecordsAfterFlyingAcrossTheWorld() throws {
        let home = getenv("TZ").map { String(cString: $0) }
        defer { setTimeZone(home) }
        
        setTimeZone("Asia/Tokyo")
        let stack = memoryStack(timeZone: TimeZoneObserver(center: center))
        let spends = SpendStore(stack: stack, kind: .spending)
        let incomes = SpendStore(stack: stack, kind: .income)
        let payments = PaymentStore(stack: stack, purchases: Fixture.purchases())
        try spends.save(Spend(amount: 300, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-10-31"))))
        try spends.save(Spend(amount: 200, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-11-01"))))
        try incomes.save(Spend(kind: .income, amount: 5_000, currencyCode: "RUB", day: try #require(Calendar.zazuna.date(fromDay: "2026-11-30"))))
        var payment = Payment(name: "Netflix", amount: 100, currencyCode: "RUB", firstBillDate: try #require(Calendar.zazuna.date(fromDay: "2026-10-01")))
        payment.createdAt = try #require(Calendar.zazuna.date(fromDay: "2026-10-15"))
        payment.setPaidAmount(120, on: try #require(Calendar.zazuna.date(fromDay: "2026-11-01")))
        try payments.save(payment)
        
        let months = {
            CashflowCalculator(calendar: .zazuna).months(
                payments: payments.payments,
                spends: spends.allSpends(),
                incomes: incomes.allSpends(),
                categories: [],
                today: Calendar.zazuna.date(fromDay: "2026-11-30")!,
                baseCode: "RUB",
                convert: Fixture.sameCurrency
            ).map { [Calendar.zazuna.dayString(from: $0.start), "\($0.outgoing.amount)", "\($0.income.amount)"] }
        }
        let inTokyo = months()
        
        setTimeZone("Pacific/Honolulu")
        center.post(name: .NSSystemTimeZoneDidChange, object: nil)
        #expect(Calendar.zazuna.timeZone.identifier == "Pacific/Honolulu")
        let inHonolulu = months()
        
        #expect(inTokyo == [["2026-10-01", "400", "0"], ["2026-11-01", "320", "5000"]])
        #expect(inHonolulu == inTokyo)
    }
    
    private func setTimeZone(_ identifier: String?) {
        if let identifier {
            setenv("TZ", identifier, 1)
        } else {
            unsetenv("TZ")
        }
        NSTimeZone.resetSystemTimeZone()
    }
}
