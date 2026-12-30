//
//  AppRouterTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AppRouterTests {
    @Test func theAddButtonFollowsTheTabAndItsSegment() throws {
        #expect(try added(on: .trends).spendForm?.kind == .spending)
        #expect(try added(on: .home).catalogKind == .subscription)
        #expect(try added(on: .home) { $0.segment = .bills }.catalogKind == .expense)
        #expect(try added(on: .home) { $0.segment = .spends }.spendForm?.kind == .spending)
        #expect(try added(on: .income).incomePlanForm != nil)
        #expect(try added(on: .income) { $0.incomeSegment = .oneTime }.spendForm?.kind == .income)
        #expect(try added(on: .income) { $0.incomeSegment = .goals }.goalForm != nil)
        #expect(try added(on: .assets).assetForm != nil)
        #expect(try added(on: .assets) { $0.assetsSegment = .debts }.debtForm != nil)
    }
    
    @Test func theSecondCommandAddsTheOtherRecord() throws {
        let income = try Usage.inSession().router
        income.selectedTab = .trends
        income.addSecondItem()
        let spending = try Usage.inSession().router
        spending.selectedTab = .income
        spending.addSecondItem()
        
        #expect(income.spendForm?.kind == .income)
        #expect(spending.spendForm?.kind == .spending)
    }
    
    @Test func newRecordsStartInTheChosenEntryCurrency() throws {
        let usage = try Usage.inSession()
        usage.currency.entryChoice = "USD"
        
        usage.router.addSpend()
        
        #expect(usage.router.spendForm?.currencyCode == "USD")
    }
    
    @Test func nothingIsAddedBeforeTheSessionOrOverASheet() throws {
        let usage = try Usage()
        let router = usage.router
        router.selectedTab = .income
        
        router.addItem()
        router.addSecondItem()
        
        #expect(!router.isShowingSheet)
        
        router.startSession()
        router.isShowingSettings = true
        router.addItem()
        router.addSecondItem()
        
        #expect(router.incomePlanForm == nil)
        #expect(router.spendForm == nil)
        
        router.isShowingSettings = false
        router.sheetAppeared()
        router.addItem()
        router.addSecondItem()
        
        #expect(router.incomePlanForm == nil)
        #expect(router.spendForm == nil)
        
        router.sheetDisappeared()
        router.addItem()
        
        #expect(router.incomePlanForm != nil)
    }
    
    @Test func editingWaitsForTheOpenSheet() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        let trip = try usage.goal("Отпуск")
        router.isShowingSettings = true
        
        router.editGoal(trip)
        router.addMove(.deposit, to: trip)
        
        #expect(router.goalForm == nil)
        #expect(router.goalMoveForm == nil)
        
        router.isShowingSettings = false
        router.editGoal(trip)
        
        #expect(router.goalForm == trip)
    }
    
    @Test func moneyGoesOnlyIntoOpenGoalsAndDebts() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        _ = try usage.goal("Отпуск", minutesAgo: 2)
        let lockedGoal = try usage.goal("Машина", minutesAgo: 1)
        let loan = try usage.debt("Кредит", 1_000, code: "USD", minutesAgo: 2)
        let lockedDebt = try usage.debt("Карта", 5_000, minutesAgo: 1)
        
        router.addMove(.deposit, to: lockedGoal)
        router.addRepayment(to: lockedDebt)
        
        #expect(!router.isShowingSheet)
        
        router.addRepayment(to: loan)
        
        #expect(router.debtPaymentForm?.debtID == loan.id)
        #expect(router.debtPaymentForm?.currencyCode == "USD")
    }
    
    @Test func anEmptyStateOpensItsOwnTabAndForm() throws {
        let bills = try Usage.inSession().router
        bills.start(.expense)
        let spending = try Usage.inSession().router
        spending.start(.spending)
        let income = try Usage.inSession().router
        income.incomeSegment = .goals
        income.start(.income)
        
        #expect(bills.selectedTab == .home)
        #expect(bills.segment == .bills)
        #expect(bills.catalogKind == .expense)
        #expect(spending.selectedTab == .home)
        #expect(spending.segment == .spends)
        #expect(spending.spendForm?.kind == .spending)
        #expect(income.selectedTab == .income)
        #expect(income.incomeSegment == .oneTime)
        #expect(income.spendForm?.kind == .income)
    }
    
    @Test func theOpenLedgerTakesBothAddCommandsOnItsTabOnly() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        let flat = try usage.asset("Квартира")
        router.selectedTab = .assets
        router.ledgerAppeared(flat.id)
        
        usage.run { router.addItem() }
        
        #expect(router.entryForm?.kind == .expense)
        #expect(router.entryForm?.assetID == flat.id)
        
        router.entryForm = nil
        usage.run { router.addSecondItem() }
        
        #expect(router.entryForm?.kind == .income)
        
        router.entryForm = nil
        router.selectedTab = .trends
        router.addItem()
        
        #expect(router.entryForm == nil)
        #expect(router.spendForm != nil)
        
        router.spendForm = nil
        router.selectedTab = .assets
        router.assetsSegment = .debts
        router.ledgerDisappeared(flat.id)
        router.addItem()
        
        #expect(router.entryForm == nil)
        #expect(router.debtForm != nil)
    }
    
    private func added(on tab: RootTab, _ prepare: (AppRouter) -> Void = { _ in }) throws -> AppRouter {
        let router = try Usage.inSession().router
        router.selectedTab = tab
        prepare(router)
        router.addItem()
        return router
    }
}
