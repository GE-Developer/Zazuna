//
//  AssistantRouteTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AssistantRouteTests {
    private let entry = AssistantEntry(month: Fixture.day("2026-11-01"), categoryID: UUID(), side: .outflow)
    
    @Test func withoutPremiumThePaywallComesFirstAndThePurchaseOpensTheAssistant() throws {
        let usage = try Usage()
        let router = usage.router
        router.startSession()
        
        router.openAssistant(entry)
        
        #expect(router.paywall == .ai)
        #expect(!router.isShowingAssistant)
        
        usage.purchases.testTier = .premium
        router.paywall = nil
        router.continueAdding()
        
        #expect(router.isShowingAssistant)
        #expect(router.assistant == entry)
    }
    
    @Test func aPaywallClosedWithoutBuyingForgetsTheAssistant() throws {
        let usage = try Usage()
        let router = usage.router
        router.startSession()
        
        router.openAssistant(entry)
        router.paywall = nil
        router.continueAdding()
        
        router.paywall = .ai
        usage.purchases.testTier = .premium
        router.paywall = nil
        router.continueAdding()
        
        #expect(!router.isShowingAssistant)
    }
    
    @Test func withPremiumTheAssistantOpensAndIsNotASheet() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.startSession()
        
        router.openAssistant(entry)
        
        #expect(router.isShowingAssistant)
        #expect(router.assistant == entry)
        #expect(router.paywall == nil)
        #expect(!router.isShowingSheet)
        
        router.closeAssistant()
        
        #expect(!router.isShowingAssistant)
    }
    
    @Test func nothingOpensOutsideASessionOrOverASheet() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        
        router.openAssistant(entry)
        #expect(!router.isShowingAssistant)
        
        router.startSession()
        router.isShowingSettings = true
        router.openAssistant(entry)
        #expect(!router.isShowingAssistant)
    }
    
    @Test func aPurchaseMadeInTheChatKeepsItOpen() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.startSession()
        router.openAssistant(entry)
        
        router.paywall = .ai
        router.paywall = nil
        router.continueAdding()
        
        #expect(router.assistant == entry)
    }
    
    @Test func aLinkOpensOnceTheAssistantIsGone() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.startSession()
        router.openAssistant(entry)
        router.assistantAppeared()
        
        router.open(.payments)
        
        #expect(!router.isShowingAssistant)
        #expect(router.selectedTab == .trends)
        
        router.assistantDisappeared()
        
        #expect(router.selectedTab == .home)
    }
    
    @Test func aLinkClosesTheSheetFirstAndTheAssistantAfterIt() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.startSession()
        router.openAssistant(entry)
        router.assistantAppeared()
        router.isShowingSettings = true
        router.sheetAppeared()
        
        router.open(.spend)
        
        #expect(!router.isShowingSettings)
        #expect(router.isShowingAssistant)
        
        router.sheetDisappeared()
        
        #expect(!router.isShowingAssistant)
        #expect(router.spendForm == nil)
        
        router.assistantDisappeared()
        
        #expect(router.selectedTab == .home)
        #expect(router.spendForm?.kind == .spending)
    }
    
    @Test func thePremiumLinkLeavesTheAssistantOpenAndAResetClosesIt() throws {
        let usage = try Usage()
        let router = usage.router
        usage.purchases.testTier = .premium
        router.startSession()
        router.openAssistant(entry)
        router.assistantAppeared()
        
        router.open(.premium)
        #expect(router.isShowingAssistant)
        
        router.reset()
        #expect(!router.isShowingAssistant)
    }
    
    @Test func aSettingsPageIsTakenOnce() throws {
        let usage = try Usage()
        let router = usage.router
        router.startSession()
        
        router.openSettings(at: .account)
        router.openSettings(at: .export)
        
        #expect(router.isShowingSettings)
        #expect(router.takeSettingsPage() == .account)
        #expect(router.takeSettingsPage() == nil)
        
        router.isShowingSettings = false
        router.openSettings(at: .language)
        router.reset()
        
        #expect(router.takeSettingsPage() == nil)
    }
}
