//
//  AppRouterSessionTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AppRouterSessionTests {
    @Test func resetClosesEverythingAndDropsTheWaitingLink() throws {
        let router = try Usage.inSession().router
        router.selectedTab = .income
        router.sheetAppeared()
        router.open(.spends)
        router.addGoal()
        router.isShowingSettings = true
        router.paymentToOpen = UUID()
        
        router.reset()
        
        #expect(!router.isSessionActive)
        #expect(router.goalForm == nil)
        #expect(!router.isShowingSettings)
        #expect(router.paymentToOpen == nil)
        #expect(router.selectedTab == .trends)
        
        router.startSession()
        
        #expect(!router.isOpeningSpends)
        #expect(!router.isShowingSheet)
    }
    
    @Test func aNewSessionForgetsTheSheetsAndFormsOfTheOldOne() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        let flat = try usage.asset("Квартира")
        router.sheetAppeared()
        router.setUnsavedChanges(true, id: UUID())
        router.ledgerAppeared(flat.id)
        
        router.reset()
        router.startSession()
        router.open(.payments)
        
        #expect(router.presentedSheets == 0)
        #expect(router.selectedTab == .home)
        
        router.selectedTab = .assets
        
        #expect(router.ledgerAsset == nil)
    }
    
    @Test func closedSheetsAreAnnouncedOnceAfterTheLastOne() throws {
        let router = try Usage.inSession().router
        var closings = 0
        router.onSheetsClosed { closings += 1 }
        
        router.sheetAppeared()
        router.sheetAppeared()
        router.sheetDisappeared()
        
        #expect(closings == 0)
        
        router.sheetDisappeared()
        
        #expect(closings == 1)
        
        router.sheetDisappeared()
        router.sheetAppeared()
        
        #expect(router.isShowingSheet)
    }
    
    @Test func everySegmentIsRememberedAfterARelaunch() throws {
        let usage = try Usage()
        usage.router.segment = .spends
        usage.router.incomeSegment = .goals
        usage.router.assetsSegment = .debts
        
        let relaunched = try usage.reopened().router
        let other = try Usage().router
        
        #expect(relaunched.segment == .spends)
        #expect(relaunched.incomeSegment == .goals)
        #expect(relaunched.assetsSegment == .debts)
        #expect(other.segment == .subscriptions)
        #expect(other.incomeSegment == .recurring)
        #expect(other.assetsSegment == .assets)
    }
}
