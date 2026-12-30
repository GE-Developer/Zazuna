//
//  AssistantNavigatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AssistantNavigatorTests {
    // MARK: - Records
    
    @Test func aRowOpensItsRecordAndAPartOpensItsParent() throws {
        let usage = try Usage.inSession()
        let records = try Records(in: usage)
        let navigator = navigator(in: usage)
        let taps: [(target: TargetRef, opened: TargetRef?)] = [
            (records.coffee, records.coffee), (records.gift, records.gift), (records.netflix, records.netflix),
            (records.charge, records.netflix), (records.plan, records.plan), (records.payday, records.plan),
            (records.trip, records.trip), (records.move, records.trip), (records.loan, records.loan),
            (records.repayment, records.loan), (records.flat, records.flat), (records.rent, records.rent),
            (records.balance, nil), (.spend(UUID()), nil), (.goalMove(UUID()), nil)
        ]
        
        for tap in taps {
            usage.run { navigator.show(tap.target) }
            #expect(takeShown(from: navigator.writer) == tap.opened)
        }
    }
    
    @Test func editingOpensTheFormOfTheRecordItself() throws {
        let usage = try Usage.inSession()
        let records = try Records(in: usage)
        let navigator = navigator(in: usage)
        let editable = [
            records.coffee, records.gift, records.netflix, records.plan, records.trip, records.move,
            records.loan, records.repayment, records.flat, records.rent, records.balance
        ]
        
        for target in editable {
            usage.run { navigator.edit(target) }
            #expect(takeForm(from: navigator.writer, router: usage.router) == target)
            #expect(takeShown(from: navigator.writer) == nil)
        }
        
        for (target, parent) in [(records.charge, records.netflix), (records.payday, records.plan)] {
            usage.run { navigator.edit(target) }
            #expect(takeForm(from: navigator.writer, router: usage.router) == nil)
            #expect(takeShown(from: navigator.writer) == parent)
        }
        
        usage.run { navigator.edit(.goal(UUID())) }
        #expect(takeForm(from: navigator.writer, router: usage.router) == nil)
    }
    
    // MARK: - Screens
    
    @Test func aScreenOpensItsTabAndSegment() throws {
        let usage = try Usage.inSession()
        let router = usage.router
        let navigator = navigator(in: usage)
        
        let payments = [AssistantScreen.bills, .oneTime, .subscriptions, .compare].map { screen in
            navigator.open(screen)
            return router.selectedTab == .home ? router.segment : nil
        }
        let incomes = [AssistantScreen.goals, .oneTimeIncome, .regularIncome].map { screen in
            navigator.open(screen)
            return router.selectedTab == .income ? router.incomeSegment : nil
        }
        let assets = [AssistantScreen.debts, .lent, .assets].map { screen in
            navigator.open(screen)
            return router.selectedTab == .assets ? router.assetsSegment : nil
        }
        
        #expect(payments == [.bills, .spends, .subscriptions, .spends])
        #expect(incomes == [.goals, .oneTime, .recurring])
        #expect(assets == [.debts, .debts, .assets])
        #expect(!router.isShowingSheet)
    }
    
    @Test func aScreenOfAnotherTabComesOutFromUnderTheAssistant() throws {
        let usage = try Usage.inSession()
        usage.purchases.testTier = .premium
        let router = usage.router
        
        for screen in [AssistantScreen.bills, .goals, .debts, .lent, .trends] {
            router.openAssistant(AssistantEntry(month: nil, categoryID: nil, side: .outflow))
            navigator(in: usage).open(screen)
            #expect(!router.isShowingAssistant)
        }
    }
    
    @Test func theUltraOfferOpensSettingsWhenThereIsNothingToBuy() throws {
        for tier in [PremiumTier.free, .premium, .ultra] {
            let usage = try Usage.inSession()
            usage.purchases.testTier = tier
            navigator(in: usage).open(.paywall)
            
            #expect(usage.router.paywall == (tier == .ultra ? nil : .ultra))
            #expect(usage.router.isShowingSettings == (tier == .ultra))
        }
        
        let gifted = try Usage.inSession()
        gifted.purchases.applyGift(true, isResolved: true)
        navigator(in: gifted).open(.paywall)
        
        #expect(gifted.router.paywall == nil)
        #expect(gifted.router.isShowingSettings)
        #expect(gifted.router.takeSettingsPage() == nil)
    }
    
    // MARK: - Helpers
    
    private struct Records {
        let coffee: TargetRef
        let gift: TargetRef
        let netflix: TargetRef
        let charge: TargetRef
        let plan: TargetRef
        let payday: TargetRef
        let trip: TargetRef
        let move: TargetRef
        let loan: TargetRef
        let repayment: TargetRef
        let flat: TargetRef
        let rent: TargetRef
        let balance: TargetRef
        
        @MainActor
        init(in usage: Usage) throws {
            let payment = try usage.payment("Netflix", 799, first: "2026-10-05")
            let salary = Fixture.plan()
            let goal = try usage.goal("Отпуск", saved: 1_000)
            let debt = try usage.debt("Кредит", 9_000, repaid: 500)
            let asset = try usage.asset("Квартира", 100)
            let entry = Fixture.entry(.income, 700, assetID: asset.id)
            let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Usage.now, calendar: Fixture.calendar)
            try usage.plans.save(salary)
            try usage.entries.save(entry)
            try usage.balance.save(start)
            coffee = .spend(try usage.spend(350, on: "2026-11-20", note: "Кофе").id)
            gift = .income(try usage.spend(5_000, on: "2026-11-20", note: "Подарок", kind: .income).id)
            netflix = .payment(payment.id)
            charge = .charge(payment: payment.id, day: "2026-11-05")
            plan = .plan(salary.id)
            payday = .expected(plan: salary.id, day: "2026-11-05")
            trip = .goal(goal.id)
            move = .goalMove(try #require(usage.moves.moves(of: goal.id).first).id)
            loan = .debt(debt.id)
            repayment = .repayment(try #require(usage.debts.payments(of: debt.id).first).id)
            flat = .asset(asset.id)
            rent = .ledgerEntry(entry.id)
            balance = .balanceRecord(start.id)
        }
    }
    
    private func navigator(in usage: Usage) -> AssistantNavigator {
        usage.run { AssistantNavigator(writer: usage.cardWriter()) }
    }
    
    private func journalRef(of spend: Spend) -> TargetRef {
        spend.kind == .income ? .income(spend.id) : .spend(spend.id)
    }
    
    private func takeShown(from writer: CardWriter) -> TargetRef? {
        let shown: [TargetRef?] = [
            writer.spends.spendToShow.map { journalRef(of: $0) },
            writer.payments.paymentToShow.map { .payment($0.id) },
            writer.plans.planToShow.map { .plan($0.id) },
            writer.goals.goalToShow.map { .goal($0.id) },
            writer.debts.debtToShow.map { .debt($0.id) },
            writer.assets.assetToShow.map { .asset($0.id) },
            writer.entries.entryToShow.map { .ledgerEntry($0.id) }
        ]
        writer.spends.spendToShow = nil
        writer.payments.paymentToShow = nil
        writer.plans.planToShow = nil
        writer.goals.goalToShow = nil
        writer.debts.debtToShow = nil
        writer.assets.assetToShow = nil
        writer.entries.entryToShow = nil
        return shown.compactMap(\.self).first
    }
    
    private func takeForm(from writer: CardWriter, router: AppRouter) -> TargetRef? {
        let forms: [TargetRef?] = [
            router.spendForm.map { journalRef(of: $0) },
            writer.payments.paymentToEdit.map { .payment($0.id) },
            router.incomePlanForm.map { .plan($0.id) },
            router.goalForm.map { .goal($0.id) },
            router.goalMoveForm.map { .goalMove($0.id) },
            router.debtForm.map { .debt($0.id) },
            router.debtPaymentForm.map { .repayment($0.id) },
            router.assetForm.map { .asset($0.id) },
            router.entryForm.map { .ledgerEntry($0.id) },
            router.balanceForm.map { .balanceRecord($0.id) }
        ]
        writer.payments.paymentToEdit = nil
        router.reset()
        return forms.compactMap(\.self).first
    }
}
