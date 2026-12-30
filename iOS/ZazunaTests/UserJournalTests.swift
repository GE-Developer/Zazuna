//
//  UserJournalTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserJournalTests {
    private let editor = SpendEditor()
    private let calculator = SpendCalculator()
    
    private func snapshot(_ spend: Spend) -> Spend {
        calculator.snapshot(of: spend, baseCode: Usage.baseCode, convert: Usage.toBase)
    }
    
    private func total(_ spends: [Spend], baseCode: String = Usage.baseCode, convert: TotalsCalculator.Conversion = Usage.toBase) -> CostSummary {
        calculator.summary(of: spends, baseCode: baseCode, convert: convert)
    }
    
    @Test func spendKeepsEveryFieldAfterRelaunch() throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories(of: .spending).first)
        let draft = Fixture.record(.spending, 0, on: "2026-11-03", code: "USD", note: "  Кофе с другом  ", categoryID: category.id)
        let spend = editor.edited(draft, amount: Decimal(string: "4.5"), from: draft, snapshot: snapshot)
        try usage.spends.save(spend)
        
        let stored = try #require(try usage.reopened().spends.spend(id: spend.id))
        
        #expect(stored.kind == .spending)
        #expect(stored.amount == Decimal(string: "4.5"))
        #expect(stored.currencyCode == "USD")
        #expect(stored.note == "Кофе с другом")
        #expect(stored.day == Fixture.day("2026-11-03"))
        #expect(stored.categoryID == category.id)
        #expect(stored.baseCode == "RUB")
        #expect(stored.baseAmount == 405)
    }
    
    @Test func foreignSpendKeepsTheRateOfTheDayItWasEntered() throws {
        let usage = try Usage()
        let spend = try usage.spend(10, on: "2026-11-03", code: "USD")
        let laterRates: TotalsCalculator.Conversion = { amount, code in code == "USD" ? amount * 100 : Usage.toBase(amount, code) }
        let laterSnapshot = { (spend: Spend) in self.calculator.snapshot(of: spend, baseCode: Usage.baseCode, convert: laterRates) }
        
        #expect(total(usage.spends.allSpends(), convert: laterRates).amount == 900)
        
        var draft = try #require(usage.spends.spend(id: spend.id))
        let initial = draft
        draft.note = "Такси"
        draft.day = Fixture.day("2026-11-04")
        try usage.spends.save(editor.edited(draft, amount: draft.amount, from: initial, snapshot: laterSnapshot))
        
        #expect(try #require(try usage.reopened().spends.spend(id: spend.id)).baseAmount == 900)
        
        let renamed = try #require(usage.spends.spend(id: spend.id))
        try usage.spends.save(editor.edited(renamed, amount: 12, from: renamed, snapshot: laterSnapshot))
        
        let repriced = try #require(try usage.reopened().spends.spend(id: spend.id))
        
        #expect(repriced.amount == 12)
        #expect(repriced.baseAmount == 1_200)
    }
    
    @Test func movingASpendToAnotherDayMovesItBetweenMonths() throws {
        let usage = try Usage()
        let moved = try usage.spend(1_000, on: "2026-11-03")
        _ = try usage.spend(500, on: "2026-11-10")
        
        var draft = try #require(usage.spends.spend(id: moved.id))
        let initial = draft
        draft.day = Fixture.day("2026-10-30")
        try usage.spends.save(editor.edited(draft, amount: draft.amount, from: initial, snapshot: snapshot))
        
        let reopened = try usage.reopened()
        
        #expect(reopened.spends.allSpends().count == 2)
        #expect(total(reopened.spends.spends(inMonthOf: Fixture.day("2026-11-01"))).amount == 500)
        #expect(total(reopened.spends.spends(inMonthOf: Fixture.day("2026-10-01"))).amount == 1_000)
        #expect(try #require(reopened.month("2026-10-15")).outgoing.amount == 1_000)
        #expect(try #require(reopened.month("2026-11-15")).outgoing.amount == 500)
        #expect(reopened.spends.journalMonths == Fixture.days("2026-11-01", "2026-10-01"))
    }
    
    @Test func deletingOneSpendKeepsTheRest() throws {
        let usage = try Usage()
        _ = try usage.spend(1_200, on: "2026-11-03", note: "Продукты")
        let taxi = try usage.spend(450, on: "2026-11-04", note: "Такси")
        _ = try usage.spend(800, on: "2026-11-05", note: "Аптека")
        try usage.spends.delete(taxi)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.spends.allSpends().map(\.note).sorted() == ["Аптека", "Продукты"])
        #expect(total(reopened.spends.allSpends()).amount == 2_000)
    }
    
    @Test func deletingACategoryKeepsItsRecords() async throws {
        let usage = try Usage()
        let spending = try #require(usage.categories.categories(of: .spending).first)
        let income = try #require(usage.categories.categories(of: .income).first)
        let spend = snapshot(Fixture.record(.spending, 1_500, on: "2026-11-03", categoryID: spending.id))
        let bonus = snapshot(Fixture.record(.income, 20_000, on: "2026-11-10", categoryID: income.id))
        try usage.spends.save(spend)
        try usage.incomes.save(bonus)
        try await usage.categories.delete(spending)
        try await usage.categories.delete(income)
        
        let reopened = try usage.reopened()
        let groups = calculator.groups(of: reopened.spends.allSpends(), categories: reopened.categories.categories, baseCode: Usage.baseCode, convert: Usage.toBase)
        
        #expect(try #require(reopened.spends.spend(id: spend.id)).categoryID == nil)
        #expect(try #require(reopened.incomes.spend(id: bonus.id)).categoryID == nil)
        #expect(groups.count == 1)
        #expect(groups.first?.category == nil)
        #expect(groups.first?.summary.amount == 1_500)
        #expect(try #require(reopened.month("2026-11-15")).income.amount == 20_000)
    }
    
    @Test func repeatingARecordTodayMakesAFreeCopy() throws {
        let usage = try Usage()
        let plan = Fixture.plan("Фриланс", amount: 30_000, first: "2026-09-05")
        try usage.plans.save(plan)
        let received = Fixture.record(.income, 30_000, on: "2026-11-05", note: "Заказ", plan: plan, planDay: "2026-11-05", planAmount: 30_000)
        try usage.incomes.save(snapshot(received))
        
        let now = Fixture.day("2026-11-28").addingTimeInterval(10 * 3_600)
        let copy = snapshot(editor.repeated(received, now: now))
        try usage.incomes.save(copy)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.incomes.spend(id: copy.id))
        
        #expect(copy.id != received.id)
        #expect(stored.day == Fixture.day("2026-11-28"))
        #expect(stored.planID == nil)
        #expect(stored.planDay == nil)
        #expect(stored.amount == 30_000)
        #expect(stored.note == "Заказ")
        #expect(reopened.incomes.allSpends().count == 2)
        #expect(try #require(reopened.incomes.spend(id: received.id)).planID == plan.id)
    }
    
    @Test func repeatingAKeptSalaryTodayDropsItsPlanDay() throws {
        let usage = try Usage()
        let plan = Fixture.plan("Фриланс", amount: 30_000, first: "2026-09-05")
        try usage.plans.save(plan)
        let received = Fixture.record(.income, 30_000, on: "2026-11-08", note: "Заказ", plan: plan, planDay: "2026-11-05", planAmount: 30_000)
        try usage.incomes.save(snapshot(received))
        try usage.plans.delete(plan)
        
        let kept = try #require(usage.incomes.spend(id: received.id))
        let copy = snapshot(editor.repeated(kept, now: Fixture.day("2026-11-28").addingTimeInterval(10 * 3_600)))
        try usage.incomes.save(copy)
        
        let reopened = try usage.reopened()
        
        #expect(kept.keptPlanDay == "2026-11-05")
        #expect(copy.keptPlanDay == nil)
        #expect(try #require(reopened.incomes.spend(id: copy.id)).keptPlanDay == nil)
        #expect(try #require(reopened.incomes.spend(id: received.id)).keptPlanDay == "2026-11-05")
    }
    
    @Test func changingBaseCurrencyRecountsOldRecordsWithoutTouchingThem() throws {
        let usage = try Usage()
        let rubles = try usage.spend(900, on: "2026-11-03")
        let dollars = try usage.spend(10, on: "2026-11-04", code: "USD")
        let toDollars: TotalsCalculator.Conversion = { amount, code in Fixture.rates.convert(amount, from: code, to: "USD") }
        
        let reopened = try usage.reopened()
        
        #expect(total(reopened.spends.allSpends(), baseCode: "USD", convert: toDollars).amount == 20)
        #expect(total(reopened.spends.allSpends()).amount == 1_800)
        #expect(try #require(reopened.spends.spend(id: rubles.id)).amount == 900)
        #expect(try #require(reopened.spends.spend(id: dollars.id)).currencyCode == "USD")
    }
    
    @Test func incomeRecordsStayOutOfSpendTotals() throws {
        let usage = try Usage()
        _ = try usage.spend(1_000, on: "2026-11-03")
        _ = try usage.spend(5_000, on: "2026-11-10", kind: .income)
        
        let reopened = try usage.reopened()
        let november = try #require(reopened.month("2026-11-15"))
        
        #expect(reopened.spends.allSpends().count == 1)
        #expect(reopened.incomes.allSpends().count == 1)
        #expect(november.outgoing.amount == 1_000)
        #expect(november.income.amount == 5_000)
    }
    
    @Test func recordInAnUnknownCurrencyIsExcludedButKept() throws {
        let usage = try Usage()
        _ = try usage.spend(700, on: "2026-11-03")
        let odd = try usage.spend(100, on: "2026-11-04", code: "XYZ")
        
        let reopened = try usage.reopened()
        let summary = total(reopened.spends.allSpends())
        
        #expect(summary.amount == 700)
        #expect(summary.excludedCount == 1)
        #expect(try #require(reopened.spends.spend(id: odd.id)).amount == 100)
    }
    
    @Test func searchFindsRecordsByNoteOrCategory() async throws {
        let usage = try Usage()
        let category = try #require(usage.categories.categories(of: .spending).first)
        _ = try usage.spend(300, on: "2026-11-03", note: "Кофе у дома")
        _ = try usage.spend(450, on: "2026-11-04", note: "Такси")
        try usage.spends.save(snapshot(Fixture.record(.spending, 900, on: "2026-11-05", note: "Ужин", categoryID: category.id)))
        
        let reopened = try usage.reopened()
        
        #expect(try await reopened.spends.loadSearch("КОФЕ", categoryIDs: []).map(\.note) == ["Кофе у дома"])
        #expect(try await reopened.spends.loadSearch("нет такого", categoryIDs: [category.id]).map(\.note) == ["Ужин"])
        #expect(try await reopened.spends.loadSearch("zzz", categoryIDs: []).isEmpty)
    }
}
