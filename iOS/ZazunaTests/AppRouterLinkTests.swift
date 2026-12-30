//
//  AppRouterLinkTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AppRouterLinkTests {
    @Test func aLinkWaitsForTheSession() throws {
        let usage = try Usage()
        let router = usage.router
        let rent = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01")
        
        router.open(.payment(rent.id))
        
        #expect(router.selectedTab == .trends)
        #expect(router.paymentToOpen == nil)
        
        router.startSession()
        
        #expect(router.selectedTab == .home)
        #expect(router.segment == .bills)
        #expect(router.paymentToOpen == rent.id)
    }
    
    @Test func aLinkClosesTheSheetsAndOpensAfterTheLastOne() throws {
        let router = try Usage.inSession().router
        router.addGoal()
        router.sheetAppeared()
        router.sheetAppeared()
        
        router.open(.spends)
        
        #expect(router.goalForm == nil)
        #expect(router.dismissCount == 1)
        #expect(!router.isOpeningSpends)
        
        router.sheetDisappeared()
        
        #expect(!router.isOpeningSpends)
        
        router.sheetDisappeared()
        
        #expect(router.isOpeningSpends)
        #expect(router.segment == .spends)
        #expect(router.selectedTab == .home)
    }
    
    @Test func aLinkIsIgnoredWhileAFormHasUnsavedChanges() throws {
        let router = try Usage.inSession().router
        let form = UUID()
        router.addGoal()
        router.sheetAppeared()
        router.setUnsavedChanges(true, id: form)
        
        router.open(.spends)
        
        #expect(router.goalForm != nil)
        #expect(router.dismissCount == 0)
        
        router.setUnsavedChanges(false, id: form)
        router.goalForm = nil
        router.sheetDisappeared()
        
        #expect(!router.isOpeningSpends)
        
        router.open(.spends)
        
        #expect(router.isOpeningSpends)
    }
    
    @Test func aSpendLinkKeepsTheSpendAlreadyBeingEntered() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.addSpend()
        let spend = try #require(router.spendForm)
        
        router.open(.spend)
        
        #expect(router.spendForm == spend)
        #expect(router.dismissCount == 0)
        
        router.spendForm = nil
        router.addRecord(.income)
        router.open(.spend)
        
        #expect(router.spendForm?.kind == .spending)
        #expect(router.segment == .spends)
    }
    
    @Test func heldLinksOpenAfterTheRelease() throws {
        let router = try Usage.inSession().router
        
        router.holdLinks()
        router.open(.spends)
        router.reset()
        router.open(.spends)
        router.startSession()
        router.sheetAppeared()
        router.sheetDisappeared()
        
        #expect(!router.isOpeningSpends)
        
        router.releaseLinks()
        
        #expect(router.isOpeningSpends)
    }
    
    @Test func theSpendLinkNeedsPremium() throws {
        let router = try Usage.inSession().router
        
        router.open(.spend)
        
        #expect(router.paywall == .quickSpend)
        #expect(router.spendForm == nil)
        #expect(router.segment == .spends)
    }
    
    @Test func thePremiumLinkOpensThePaywallOnlyWithoutPremium() throws {
        let free = try Usage.inSession()
        let paid = try Usage.inSession()
        paid.purchases.testTier = .premium
        
        free.router.open(.premium)
        paid.router.open(.premium)
        
        #expect(free.router.paywall == .widgets)
        #expect(paid.router.paywall == nil)
    }
    
    @Test func thePaymentsLinkLeavesOnlyTheSpendsSegment() throws {
        let bills = try Usage.inSession().router
        bills.segment = .bills
        bills.open(.payments)
        let spends = try Usage.inSession().router
        spends.segment = .spends
        spends.open(.payments)
        
        #expect(bills.segment == .bills)
        #expect(spends.segment == .subscriptions)
        #expect(bills.selectedTab == .home)
    }
}
