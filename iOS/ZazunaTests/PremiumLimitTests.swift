//
//  PremiumLimitTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct PremiumLimitTests {
    @Test func subscriptionsAndBillsShareTheTwoFreePayments() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 100, first: "2026-01-15")
        
        #expect(usage.payments.canAdd)
        
        var rent = Fixture.payment(name: "Аренда", kind: .expense, amount: 45_000, first: "2026-01-01")
        rent.isArchived = true
        try usage.payments.save(rent)
        
        #expect(!usage.payments.canAdd)
    }
    
    @Test func aLockedPaymentTakesTheSlotOfADeletedOne() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-01-15", minutesAgo: 3)
        let spotify = try usage.payment("Spotify", 200, first: "2026-01-20", minutesAgo: 2)
        _ = try usage.payment("YouTube", 300, first: "2026-02-01", minutesAgo: 1)
        
        try usage.payments.delete(netflix)
        
        #expect(usage.payments.payments.map(\.name) == ["Spotify", "YouTube"])
        #expect(!usage.payments.canAdd)
        
        try usage.payments.delete(spotify)
        
        #expect(usage.payments.canAdd)
    }
    
    @Test func anAssetWithoutAValueTakesTheFreeSlotUntilItIsDeleted() throws {
        let usage = try Usage()
        let car = try usage.asset("Машина", category: .vehicles)
        
        #expect(!usage.assets.canAdd)
        
        try usage.assets.delete(car)
        
        #expect(usage.assets.canAdd)
    }
    
    @Test func onlyAnActiveGoalTakesTheFreeSlot() throws {
        let usage = try Usage()
        
        #expect(usage.goals.canAdd)
        
        let trip = try usage.goal("Отпуск")
        
        #expect(!usage.goals.canAdd)
        
        try usage.goals.setCompleted(trip, at: Usage.now)
        
        #expect(usage.goals.canAdd)
        
        try usage.goals.setCompleted(trip, at: nil)
        
        #expect(!usage.goals.canAdd)
    }
    
    @Test func onlyAnUnpaidDebtTakesTheFreeSlot() throws {
        let usage = try Usage()
        
        #expect(usage.debts.canAdd)
        
        let loan = try usage.debt("Кредит", 1_000)
        
        #expect(!usage.debts.canAdd)
        
        let repayment = DebtPayment(debtID: loan.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-11-20"))
        try usage.debts.save(repayment)
        
        #expect(usage.debts.canAdd)
        
        try usage.debts.delete(repayment)
        
        #expect(!usage.debts.canAdd)
        
        usage.purchases.testTier = .premium
        
        #expect(usage.debts.canAdd)
    }
    
    @Test func bothSidesOfDebtsShareTheFreeSlot() throws {
        let usage = try Usage()
        let sasha = try usage.debt("Саша", 1_000, kind: .lent, minutesAgo: 2)
        
        #expect(!usage.debts.canAdd)
        
        let loan = try usage.debt("Кредит", 5_000, minutesAgo: 1)
        
        #expect(usage.debts.activeDebts.map(\.id) == [sasha.id])
        #expect(usage.debts.lockedDebts.map(\.id) == [loan.id])
        
        try usage.debts.save(DebtPayment(debtID: sasha.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
        
        #expect(usage.debts.activeDebts.map(\.id) == [loan.id])
        #expect(usage.debts.repaidDebts.map(\.id) == [sasha.id])
        #expect(!usage.debts.canAdd)
        
        try usage.debts.delete(loan)
        
        #expect(usage.debts.canAdd)
    }
    
    @Test func paymentsAndAssetsStopAtTheFreeLimitUntilPremium() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-01-15")
        
        #expect(usage.payments.canAdd)
        #expect(usage.assets.canAdd)
        
        _ = try usage.payment("Spotify", 299, first: "2026-01-20")
        try usage.assets.save(Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB"))
        
        #expect(!usage.payments.canAdd)
        #expect(!usage.assets.canAdd)
        
        usage.purchases.testTier = .premium
        
        #expect(usage.payments.canAdd)
        #expect(usage.assets.canAdd)
    }
    
    @Test func raisingARepaidDebtNeedsAFreeSlot() throws {
        let usage = try Usage()
        let old = Debt(name: "Старый", amount: 1_000, currencyCode: "RUB")
        try usage.debts.save(old, initial: DebtPayment(debtID: old.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
        try usage.debts.save(Debt(name: "Текущий", amount: 5_000, currencyCode: "RUB"))
        var raised = old
        raised.amount = 2_000
        
        #expect(usage.debts.allowsReopening(old, repaid: 1_000))
        #expect(!usage.debts.allowsReopening(raised, repaid: 1_000))
        
        usage.purchases.testTier = .premium
        
        #expect(usage.debts.allowsReopening(raised, repaid: 1_000))
    }
}

struct PremiumRulesTests {
    @Test func freeVersionShowsOnlyTheFirstItems() {
        #expect(PremiumRules.available([1, 2, 3, 4], limit: PremiumRules.freePayments, isPremium: false) == [1, 2])
        #expect(PremiumRules.available([1, 2, 3, 4], limit: PremiumRules.freePayments, isPremium: true) == [1, 2, 3, 4])
    }
    
    @Test func addingIsLimitedWithoutPremium() {
        #expect(PremiumRules.canAddPayment(to: 1, isPremium: false))
        #expect(!PremiumRules.canAddPayment(to: 2, isPremium: false))
        #expect(PremiumRules.canAddPayment(to: 100, isPremium: true))
        #expect(PremiumRules.canAddAsset(to: 0, isPremium: false))
        #expect(!PremiumRules.canAddAsset(to: 1, isPremium: false))
        #expect(PremiumRules.canAddAsset(to: 100, isPremium: true))
    }
}
