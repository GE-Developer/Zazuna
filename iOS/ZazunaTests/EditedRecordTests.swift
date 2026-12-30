//
//  EditedRecordTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct EditedRecordTests {
    private let spends = SpendEditor()
    private let payments = PaymentEditor()
    private let goals = GoalCalculator(calendar: Fixture.calendar)
    private let ledger = AssetLedgerCalculator(calendar: Fixture.calendar)
    
    private func snapshot(_ spend: Spend, rate: Decimal) -> Spend {
        SpendCalculator().snapshot(of: spend, baseCode: Usage.baseCode) { amount, _ in amount * rate }
    }
    
    private func exchange(rate: Decimal) -> ConversionCalculator.Exchange {
        { amount, source, target in source == target ? amount : amount * rate }
    }
    
    @Test func spendEditedFromTheStoredRecordRecountsItsMainCurrencySum() {
        let stored = snapshot(Fixture.record(.spending, 10, on: "2026-11-03", code: "USD"), rate: 90)
        let today = { (spend: Spend) in snapshot(spend, rate: 100) }
        var bigger = stored
        bigger.amount = 12
        var euros = stored
        euros.currencyCode = "EUR"
        var renamed = stored
        renamed.note = "Такси"
        
        #expect(stored.baseAmount == 900)
        #expect(spends.edited(bigger, amount: 12, from: stored, snapshot: today).baseAmount == 1_200)
        #expect(spends.edited(euros, amount: 10, from: stored, snapshot: today).baseAmount == 1_000)
        #expect(spends.edited(renamed, amount: 10, from: stored, snapshot: today).baseAmount == 900)
        #expect(spends.edited(bigger, amount: 12, from: bigger, snapshot: today).baseAmount == 900)
    }
    
    @Test func paymentEditedFromTheStoredRecordAsksThePriceQuestion() {
        let stored = Fixture.payment(amount: Decimal(string: "9.99"), code: "EUR")
        var proposal = stored
        proposal.amount = Decimal(string: "12.99")
        let edited = payments.edited(proposal, amount: proposal.amount, from: stored)
        
        #expect(payments.needsPriceQuestion(edited, initial: stored, hasPastPayments: true))
        #expect(!payments.needsPriceQuestion(edited, initial: stored, hasPastPayments: false))
        #expect(!payments.needsPriceQuestion(edited, initial: edited, hasPastPayments: true))
        #expect(!payments.needsCurrencyQuestion(edited, initial: stored, hasPastPayments: true))
    }
    
    @Test func paymentMovedToAnotherCurrencyAsksTheCurrencyQuestionAndDropsItsMarks() {
        var stored = Fixture.payment(amount: 10, code: "USD")
        stored.paidAmounts = ["2026-10-15": 11]
        stored.rememberPrice(9, until: Fixture.day("2026-06-01"))
        var proposal = stored
        proposal.currencyCode = "EUR"
        let edited = payments.edited(proposal, amount: 10, from: stored)
        let kept = payments.edited(proposal, amount: 10, from: proposal)
        
        #expect(payments.needsCurrencyQuestion(edited, initial: stored, hasPastPayments: true))
        #expect(!payments.needsCurrencyQuestion(edited, initial: stored, hasPastPayments: false))
        #expect(!payments.needsPriceQuestion(edited, initial: stored, hasPastPayments: true))
        #expect(edited.paidAmounts.isEmpty)
        #expect(edited.pastPrices.isEmpty)
        #expect(kept.paidAmounts == ["2026-10-15": 11])
    }
    
    @Test func goalMoveEditedFromTheStoredRecordRecountsItsGoalSum() {
        let move = GoalMove(goalID: UUID(), amount: 100, currencyCode: "USD", day: Fixture.day("2026-11-03"))
        let stored = goals.snapshot(of: move, goalCode: "RUB", exchange: exchange(rate: 90))
        let today = exchange(rate: 100)
        var bigger = stored
        bigger.amount = 120
        var renamed = stored
        renamed.note = "  Отпуск  "
        let kept = goals.edited(renamed, amount: 100, from: stored, goalCode: "RUB", exchange: today)
        
        #expect(stored.goalAmount == 9_000)
        #expect(goals.edited(bigger, amount: 120, from: stored, goalCode: "RUB", exchange: today).goalAmount == 12_000)
        #expect(goals.edited(stored, amount: 100, from: stored, goalCode: "EUR", exchange: exchange(rate: 2)).goalAmount == 200)
        #expect(kept.goalAmount == 9_000)
        #expect(kept.note == "Отпуск")
        #expect(goals.edited(bigger, amount: 120, from: bigger, goalCode: "RUB", exchange: today).goalAmount == 9_000)
    }
    
    @Test func ledgerEntryEditedFromTheStoredRecordRecountsItsAssetSum() {
        let entry = AssetEntry(assetID: UUID(), kind: .income, category: .interest, amount: 100, currencyCode: "USD", day: Fixture.day("2026-11-03"))
        let stored = ledger.snapshot(of: entry, assetCode: "RUB", exchange: exchange(rate: 90))
        let today = exchange(rate: 100)
        var bigger = stored
        bigger.amount = 120
        var renamed = stored
        renamed.note = "Проценты"
        
        #expect(stored.assetAmount == 9_000)
        #expect(ledger.edited(bigger, amount: 120, from: stored, assetCode: "RUB", exchange: today).assetAmount == 12_000)
        #expect(ledger.edited(renamed, amount: 100, from: stored, assetCode: "RUB", exchange: today).assetAmount == 9_000)
        #expect(ledger.edited(bigger, amount: 120, from: bigger, assetCode: "RUB", exchange: today).assetAmount == 9_000)
    }
    
    @Test func markAsPaidStartsFromTheNamedAmountAndSavesIt() throws {
        let usage = try Usage()
        let payment = try usage.payment("Netflix", 40, first: "2026-10-15")
        let due = Fixture.day("2026-11-15")
        let sheet = usage.run { PaidAmountViewModel(payment: payment, date: due, amount: 45) }
        
        #expect(sheet.amount.value == 45)
        #expect(sheet.hasChanges)
        #expect(sheet.canSave)
        
        let isSaved = usage.run { sheet.save() }
        
        #expect(isSaved)
        #expect(usage.payments.payment(id: payment.id)?.paidAmount(on: due) == 45)
    }
    
    @Test func namedAmountChangesAnExistingMark() throws {
        let usage = try Usage()
        let payment = try usage.payment("Netflix", 40, first: "2026-10-15")
        let due = Fixture.day("2026-10-15")
        try usage.payments.setPaidAmount(42, on: due, of: payment.id)
        let marked = try #require(usage.payments.payment(id: payment.id))
        let unchanged = usage.run { PaidAmountViewModel(payment: marked, date: due) }
        let named = usage.run { PaidAmountViewModel(payment: marked, date: due, amount: 45) }
        
        #expect(unchanged.amount.value == 42)
        #expect(!unchanged.canSave)
        #expect(named.canSave)
        
        let isSaved = usage.run { named.save() }
        
        #expect(isSaved)
        #expect(usage.payments.payment(id: payment.id)?.paidAmount(on: due) == 45)
    }
}
