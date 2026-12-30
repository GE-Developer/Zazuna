//
//  UserPremiumTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserPremiumTests {
    private func created(_ minutesAgo: Double) -> Date {
        Fixture.day("2026-01-01").addingTimeInterval(12 * 3_600 - minutesAgo * 60)
    }
    
    private func goal(_ name: String, minutesAgo: Double, in usage: Usage) throws -> Goal {
        let goal = Goal(name: name, currencyCode: "RUB", target: 100_000, createdAt: created(minutesAgo))
        try usage.goals.save(goal, initial: GoalMove(goalID: goal.id, amount: 10_000, currencyCode: "RUB", day: Fixture.day("2026-11-01")))
        return goal
    }
    
    private func asset(_ name: String, minutesAgo: Double, in usage: Usage) throws {
        var asset = Asset(name: name, amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        asset.createdAt = created(minutesAgo)
        try usage.assets.save(asset)
    }
    
    @Test func premiumEndingDeletesNothingAndReturningOpensEverything() throws {
        let usage = try Usage()
        
        usage.purchases.testTier = .premium
        _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 4)
        _ = try usage.payment("Spotify", 299, first: "2026-01-20", minutesAgo: 3)
        _ = try usage.payment("YouTube", 400, first: "2026-02-01", minutesAgo: 2)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 1)
        try asset("Квартира", minutesAgo: 2, in: usage)
        try asset("Дача", minutesAgo: 1, in: usage)
        _ = try goal("Отпуск", minutesAgo: 2, in: usage)
        _ = try goal("Машина", minutesAgo: 1, in: usage)
        usage.purchases.testTier = nil
        
        let free = try usage.reopened()
        
        #expect(free.payments.payments.map(\.name) == ["Netflix", "Spotify"])
        #expect(free.payments.lockedPayments.map(\.name) == ["YouTube", "Аренда"])
        #expect(free.header(.subscription).amount == 1_098)
        #expect(free.header(.expense).amount == 0)
        #expect(try #require(free.month("2026-11-28")).outgoing.amount == 1_098)
        #expect(free.assets.assets.map(\.name) == ["Квартира"])
        #expect(free.assets.lockedAssets.map(\.name) == ["Дача"])
        #expect(free.goals.activeGoals.map(\.name) == ["Отпуск"])
        #expect(free.goals.lockedGoals.map(\.name) == ["Машина"])
        #expect(try free.stack.count(of: PaymentEntity.self) == 4)
        #expect(try free.stack.count(of: AssetEntity.self) == 2)
        #expect(try free.stack.count(of: GoalMoveEntity.self) == 2)
        
        usage.purchases.testTier = .premium
        let returned = try usage.reopened()
        
        #expect(returned.payments.payments.count == 4)
        #expect(returned.payments.lockedPayments.isEmpty)
        #expect(returned.header(.expense).amount == 45_000)
        #expect(returned.assets.assets.count == 2)
        #expect(returned.goals.activeGoals.count == 2)
        #expect(returned.goals.activeGoals.allSatisfy { returned.goalService.saved(in: $0) == 10_000 })
    }
    
    @Test func lockedPaymentCanBeDeletedButNotOpenedForEditing() throws {
        let usage = try Usage()
        _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 3)
        _ = try usage.payment("Spotify", 299, first: "2026-01-20", minutesAgo: 2)
        let locked = try usage.payment("YouTube", 400, first: "2026-02-01", minutesAgo: 1)
        
        #expect(usage.payments.payment(id: locked.id) == nil)
        #expect(!PremiumRules.canAddPayment(to: usage.payments.payments.count, isPremium: false))
        
        try usage.payments.delete(locked)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.payments.payments.map(\.name) == ["Netflix", "Spotify"])
        #expect(reopened.payments.lockedPayments.isEmpty)
        #expect(try reopened.stack.count(of: PaymentEntity.self) == 2)
    }
    
    @Test func completingTheFreeGoalOpensTheNextOne() throws {
        let usage = try Usage()
        
        usage.purchases.testTier = .premium
        _ = try goal("Отпуск", minutesAgo: 2, in: usage)
        _ = try goal("Машина", minutesAgo: 1, in: usage)
        usage.purchases.testTier = nil
        
        var vacation = try #require(usage.goals.activeGoals.first)
        
        #expect(vacation.name == "Отпуск")
        #expect(!usage.goals.canAdd)
        
        vacation.completedAt = Usage.today
        try usage.goals.save(vacation)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.goals.activeGoals.map(\.name) == ["Машина"])
        #expect(reopened.goals.completedGoals.map(\.name) == ["Отпуск"])
        #expect(reopened.goals.lockedGoals.isEmpty)
        #expect(reopened.goals.goals.allSatisfy { reopened.goalService.saved(in: $0) == 10_000 })
    }
}
