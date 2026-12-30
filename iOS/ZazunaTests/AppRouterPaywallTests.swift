//
//  AppRouterPaywallTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AppRouterPaywallTests {
    @Test func aFullFreeLimitOpensItsPaywallInsteadOfTheForm() throws {
        let router = try fullUsage().router
        
        router.addPayment(.subscription)
        
        #expect(router.paywall == .limit)
        #expect(router.catalogKind == nil)
        
        router.paywall = nil
        router.addAsset()
        
        #expect(router.paywall == .assetLimit)
        #expect(router.assetForm == nil)
        
        router.paywall = nil
        router.addGoal()
        
        #expect(router.paywall == .goalLimit)
        #expect(router.goalForm == nil)
        
        router.paywall = nil
        router.addDebt()
        
        #expect(router.paywall == .debtLimit)
        #expect(router.debtForm == nil)
    }
    
    @Test func aPurchaseContinuesWhatThePaywallStopped() throws {
        #expect(try bought { $0.add($0.segment) }.catalogKind == .subscription)
        #expect(try bought { $0.start(.expense) }.catalogKind == .expense)
        #expect(try bought { $0.addAsset() }.assetForm != nil)
        #expect(try bought { $0.addGoal() }.goalForm != nil)
        #expect(try bought { $0.addDebt() }.debtForm != nil)
        #expect(try bought { $0.open(.spend) }.spendForm?.kind == .spending)
        #expect(try !bought { $0.unlock() }.isShowingSheet)
    }
    
    @Test func aPaywallClosedWithoutBuyingAddsNothing() throws {
        let router = try fullUsage().router
        
        router.addGoal()
        router.paywall = nil
        router.continueAdding()
        
        #expect(!router.isShowingSheet)
    }
    
    @Test func aPurchaseReturnsTheGoalThatNeededASlot() throws {
        let usage = try fullUsage()
        let watch = try usage.goal("Часы", completed: "2026-10-01")
        
        usage.router.restoreAfterPaywall(watch)
        
        #expect(usage.router.paywall == .goalLimit)
        
        buy(in: usage)
        
        #expect(usage.goals.goal(id: watch.id)?.isCompleted == false)
        #expect(usage.router.goalForm == nil)
    }
    
    @Test func aNewGoalForgetsTheOneThatWaitedForASlot() throws {
        let usage = try fullUsage()
        let watch = try usage.goal("Часы", completed: "2026-10-01")
        usage.router.restoreAfterPaywall(watch)
        usage.router.paywall = nil
        usage.router.continueAdding()
        
        usage.router.addGoal()
        buy(in: usage)
        
        #expect(usage.router.goalForm != nil)
        #expect(usage.goals.goal(id: watch.id)?.isCompleted == true)
    }
    
    @Test func aLinkThatClosedThePaywallWinsOverTheStoppedAdd() throws {
        let usage = try fullUsage()
        let router = usage.router
        router.selectedTab = .assets
        router.addAsset()
        router.sheetAppeared()
        usage.purchases.testTier = .premium
        
        router.open(.payments)
        router.continueAdding()
        
        #expect(router.paywall == nil)
        #expect(router.assetForm == nil)
        
        router.sheetDisappeared()
        
        #expect(router.selectedTab == .home)
        #expect(!router.isShowingSheet)
    }
    
    private func fullUsage() throws -> Usage {
        let usage = try Usage.inSession()
        _ = try usage.payment("Netflix", 100, first: "2026-01-15", minutesAgo: 2)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 1)
        _ = try usage.asset("Квартира")
        _ = try usage.goal("Отпуск")
        _ = try usage.debt("Кредит", 1_000)
        return usage
    }
    
    private func bought(_ stopped: (AppRouter) -> Void) throws -> AppRouter {
        let usage = try fullUsage()
        stopped(usage.router)
        buy(in: usage)
        return usage.router
    }
    
    private func buy(in usage: Usage) {
        usage.purchases.testTier = .premium
        usage.router.paywall = nil
        usage.router.continueAdding()
    }
}
