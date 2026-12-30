//
//  BalanceWidgetTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct BalanceWidgetTests {
    private let builder = WidgetSnapshotBuilder()
    private let moment = Fixture.moment("2026-11-20", 15)
    private let start = WidgetBalance(day: "2026-11-20", amount: 50_000, excludedCount: 0, changes: [])
    
    private func summary(_ amount: Decimal, excluded: Int = 0) -> CostSummary {
        CostSummary(amount: amount, excludedCount: excluded)
    }
    
    private func source(_ payments: [Payment], balance: WidgetBalance?) -> WidgetSource {
        WidgetSource(
            payments: payments,
            isPremium: true,
            premiumUntil: nil,
            languageID: "ru",
            accentColor: .hamster,
            baseCode: "RUB",
            rates: Fixture.rates,
            spends: nil,
            balance: balance
        )
    }
    
    private func schedule(of snapshot: WidgetSnapshot, at date: Date) -> WidgetSchedule {
        WidgetSchedule(today: date, baseCode: snapshot.baseCode, dues: snapshot.dues, spends: snapshot.spends, balance: snapshot.balance)
    }
    
    private func total(at date: Date, payments: [Payment] = [], balance: WidgetBalance?) -> CostSummary? {
        schedule(of: builder.snapshot(of: source(payments, balance: balance), now: moment), at: date).balanceTotal
    }
    
    @Test func snapshotWithoutBalanceDecodes() throws {
        let json = """
            {
              "isPremium" : true,
              "premiumUntil" : 818035200,
              "languageID" : "ru",
              "accentColor" : "hamster",
              "baseCode" : "RUB",
              "dues" : [
                {
                  "paymentID" : "6F9619FF-8B86-D011-B42D-00C04FC964FF",
                  "name" : "Аренда",
                  "amount" : 30000,
                  "currencyCode" : "RUB",
                  "baseAmount" : 30000,
                  "day" : "2026-11-25",
                  "isPaid" : false
                }
              ],
              "spends" : {
                "month" : "2026-11",
                "amount" : 1200,
                "categories" : []
              }
            }
            """
        let snapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(json.utf8))
        
        #expect(snapshot.balance == nil)
        #expect(snapshot.premiumUntil == Date(timeIntervalSinceReferenceDate: 818_035_200))
        #expect(snapshot.dues.map(\.day) == ["2026-11-25"])
        #expect(snapshot.dues.first?.baseAmount == Decimal(30_000))
        #expect(snapshot.spends?.amount == Decimal(1_200))
        #expect(schedule(of: snapshot, at: Fixture.day("2026-11-26")).balanceTotal == nil)
    }
    
    @Test func snapshotCarriesTheSourceBalance() throws {
        let store = WidgetStore(folder: try TestPlace.folder())
        let amount = try #require(Decimal(string: "-2300.5"))
        let balance = WidgetBalance(
            day: "2026-11-20",
            amount: amount,
            excludedCount: 1,
            changes: [WidgetBalance.Change(day: "2026-11-24", amount: 1_700, excludedCount: 0)]
        )
        let snapshot = builder.snapshot(of: source([Fixture.payment(amount: 799, first: "2026-01-21")], balance: balance), now: moment)
        
        #expect(snapshot.balance == balance)
        #expect(store.save(snapshot))
        #expect(store.load() == snapshot)
        #expect(store.load()?.balance == balance)
    }
    
    @Test func entryOnTheSnapshotDayShowsTheBalanceAsIs() {
        let balance = WidgetBalance(
            day: "2026-11-20",
            amount: 50_000,
            excludedCount: 2,
            changes: [WidgetBalance.Change(day: "2026-11-21", amount: -300, excludedCount: 1)]
        )
        let payments = [
            Fixture.payment(name: "Netflix", amount: 799, first: "2026-01-20"),
            Fixture.payment(name: "Spotify", amount: 1_000, first: "2026-01-21")
        ]
        let asIs = summary(Decimal(50_000), excluded: 2)
        
        #expect(total(at: moment, payments: payments, balance: balance) == asIs)
        #expect(total(at: Fixture.day("2026-11-21").addingTimeInterval(-1), payments: payments, balance: balance) == asIs)
        #expect(total(at: Fixture.day("2026-11-19"), payments: payments, balance: balance) == asIs)
    }
    
    @Test func midnightEntrySubtractsThatDaysDues() {
        let payments = [
            Fixture.payment(name: "Netflix", amount: 799, first: "2026-01-21"),
            Fixture.payment(name: "Аренда", kind: .expense, amount: 30_000, first: "2026-01-23")
        ]
        
        #expect(total(at: Fixture.day("2026-11-21"), payments: payments, balance: start) == summary(Decimal(50_000 - 799)))
        #expect(total(at: Fixture.day("2026-11-22"), payments: payments, balance: start) == summary(Decimal(50_000 - 799)))
        #expect(total(at: Fixture.day("2026-11-23"), payments: payments, balance: start) == summary(Decimal(50_000 - 799 - 30_000)))
    }
    
    @Test func duesOnOrBeforeTheSnapshotDayAreInside() {
        let payments = [
            Fixture.payment(name: "Фитнес", amount: 1_000, first: "2026-01-15"),
            Fixture.payment(name: "Netflix", amount: 799, first: "2026-01-20")
        ]
        let dues = builder.snapshot(of: source(payments, balance: start), now: moment).dues
        
        #expect(dues.filter { $0.day <= start.day }.map(\.day) == ["2026-11-15", "2026-11-20"])
        #expect(total(at: Fixture.day("2026-11-21"), payments: payments, balance: start) == summary(Decimal(50_000)))
        #expect(total(at: Fixture.day("2026-11-27"), payments: payments, balance: start) == summary(Decimal(50_000)))
    }
    
    @Test func dueWithoutAFixedAmountSubtractsNothing() {
        var power = Fixture.payment(name: "Свет", kind: .expense, amount: nil, first: "2026-01-21")
        
        #expect(total(at: Fixture.day("2026-11-21"), payments: [power], balance: start) == summary(Decimal(50_000)))
        
        power.setPaidAmount(2_400, on: Fixture.day("2026-11-21"))
        
        #expect(total(at: Fixture.day("2026-11-21"), payments: [power], balance: start) == summary(Decimal(50_000 - 2_400)))
    }
    
    @Test func dueWithoutARateMakesItApproximate() {
        let payments = [
            Fixture.payment(name: "Steam", amount: 10, code: "ZZZ", first: "2026-01-21"),
            Fixture.payment(name: "iCloud", amount: 10, code: "USD", first: "2026-01-22")
        ]
        
        #expect(total(at: moment, payments: payments, balance: start) == summary(Decimal(50_000)))
        #expect(total(at: Fixture.day("2026-11-21"), payments: payments, balance: start) == summary(Decimal(50_000), excluded: 1))
        #expect(total(at: Fixture.day("2026-11-22"), payments: payments, balance: start) == summary(Decimal(50_000 - 900), excluded: 1))
    }
    
    @Test func futureDatedChangesArriveOnTheirDay() {
        let balance = WidgetBalance(
            day: "2026-11-20",
            amount: 50_000,
            excludedCount: 0,
            changes: [
                WidgetBalance.Change(day: "2026-11-22", amount: -300, excludedCount: 0),
                WidgetBalance.Change(day: "2026-11-24", amount: 2_000, excludedCount: 1)
            ]
        )
        
        #expect(total(at: Fixture.day("2026-11-21"), balance: balance) == summary(Decimal(50_000)))
        #expect(total(at: Fixture.day("2026-11-22"), balance: balance) == summary(Decimal(50_000 - 300)))
        #expect(total(at: Fixture.day("2026-11-23"), balance: balance) == summary(Decimal(50_000 - 300)))
        #expect(total(at: Fixture.day("2026-11-24"), balance: balance) == summary(Decimal(50_000 - 300 + 2_000), excluded: 1))
    }
    
    @Test func noBalanceMeansNoRow() {
        let payments = [Fixture.payment(amount: 799, first: "2026-01-21")]
        
        #expect(WidgetSchedule(today: moment, baseCode: "RUB", dues: []).balanceTotal == nil)
        #expect(builder.snapshot(of: source(payments, balance: nil), now: moment).balance == nil)
        #expect(total(at: moment, payments: payments, balance: nil) == nil)
        #expect(total(at: Fixture.day("2026-11-21"), payments: payments, balance: nil) == nil)
    }
    
    @MainActor
    @Test func balanceLineIsSpokenWithoutTheApproximateSign() {
        let money = MoneyFormatter(locale: Locale(identifier: "ru_RU"))
        let exact = money.minusStrings(money.roundedStrings(-2_300, code: "RUB"))
        let approximate = money.approximateStrings(exact, if: true)
        
        #expect(money.approximateStrings(exact, if: false) == exact)
        #expect(exact.spokenText == exact.rounded)
        #expect(approximate.spokenText == String(format: L10n("Amount.converted.spoken"), exact.rounded))
        #expect(approximate.spokenText != approximate.rounded)
    }
    
    @MainActor
    @Test func everyEntryMatchesTheAppBalanceOfItsDay() async throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let service = usage.balanceService(currency: try Usage.currency())
        let power = Fixture.payment(name: "Свет", kind: .expense, amount: nil, first: "2026-01-23")
        _ = try usage.payment("Фитнес", 1_000, first: "2026-01-15", minutesAgo: 2)
        _ = try usage.payment("Netflix", 799, first: "2026-01-21", minutesAgo: 1)
        try usage.payments.save(power)
        try usage.payments.setPaidAmount(2_400, on: Fixture.day("2026-11-23"), of: power.id)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-10", 9), calendar: Fixture.calendar))
        _ = try usage.spend(1_000, on: "2026-11-12", createdAt: Fixture.moment("2026-11-12", 10))
        _ = try usage.spend(300, on: "2026-11-22", createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.spend(2_000, on: "2026-11-24", kind: .income, createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.spend(20, on: "2026-11-25", code: "USD", createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.spend(5, on: "2026-11-26", code: "ZZZ", createdAt: Fixture.moment("2026-11-13", 10))
        
        let balance = try await service.load(today: moment).widget
        let snapshot = builder.snapshot(of: source(usage.payments.payments, balance: balance), now: moment)
        let dates = [moment] + (21...27).map { Fixture.day("2026-11-\($0)") }
        let expected: [(amount: Decimal, excluded: Int)] = [
            (48_000, 0), (47_201, 0), (46_901, 0), (44_501, 0), (46_501, 0), (44_701, 0), (44_701, 1), (44_701, 1)
        ]
        
        #expect(usage.payments.payments.count == 3)
        
        for (date, value) in zip(dates, expected) {
            #expect(schedule(of: snapshot, at: date).balanceTotal == summary(value.amount, excluded: value.excluded))
            #expect(try await service.load(today: date).summary == BalanceSummary(amount: value.amount, excludedCount: value.excluded))
        }
    }
}
