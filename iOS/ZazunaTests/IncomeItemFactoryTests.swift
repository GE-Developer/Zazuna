//
//  IncomeItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct IncomeItemFactoryTests {
    @Test func aPaydayIsOverdueFromTheNextMorning() throws {
        let usage = try Usage()
        let plan = Fixture.plan()
        
        let items = usage.run {
            Fixture.days("2026-11-27", "2026-11-28", "2026-11-29").map { IncomeItemFactory().item(for: ExpectedIncome(plan: plan, date: $0), today: Usage.now) }
        }
        
        #expect(items.map(\.isOverdue) == [true, false, false])
    }
    
    @Test func theNextPaydayPassesReceivedAndSkippedOnes() throws {
        let usage = try Usage()
        let plan = Fixture.plan(skipped: ["2027-01-05"])
        let paused = Fixture.plan(paused: "2026-11-01")
        let early = Fixture.record(.income, 90_000, on: "2026-11-27", plan: plan, planDay: "2026-12-05")
        
        usage.run {
            let factory = IncomeItemFactory()
            
            #expect(factory.dueText(of: plan, received: [], today: Usage.now) == due(on: "2026-12-05"))
            #expect(factory.dueText(of: plan, received: [early], today: Usage.now) == due(on: "2027-02-05"))
            #expect(factory.dueText(of: paused, received: [], today: Usage.now) == L10n("PaymentDetail.inactive"))
        }
    }
    
    @Test func theSetAsideSumCountsOnlyWhatTheGoalsStillTake() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", target: 1_000, saved: 1_000, minutesAgo: 2)
        let car = try usage.goal("Машина", target: 5_000, saved: 2_000, minutesAgo: 1)
        var plan = Fixture.plan()
        plan.goalSplits = [trip.id: 500, car.id: 4_000]
        var varying = plan
        varying.amount = nil
        var reached = plan
        reached.goalSplits = [trip.id: 500]
        
        usage.run {
            let factory = IncomeItemFactory()
            let item = factory.item(for: ExpectedIncome(plan: plan, date: Usage.today), today: Usage.now)
            
            #expect(item.categoryTitle == setAside(3_000))
            #expect(factory.setAsideText(of: varying) == setAside(4_000))
            #expect(factory.setAsideText(of: reached) == nil)
        }
    }
    
    @Test func anIncomeRowShowsWhatItSetAsideForGoals() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск")
        let salary = try usage.spend(90_000, on: "2026-11-05", note: "Зарплата", kind: .income)
        let gift = try usage.spend(5_000, on: "2026-11-20", note: "Подарок", kind: .income)
        try usage.goalService.save(income: salary, shares: [GoalShare(goalID: trip.id, amount: 9_000)])
        
        usage.run {
            let row = SpendItemFactory().item(for: salary)
            
            #expect(row.setAsideText == setAside(9_000))
            #expect(row.accessibilityLabel.hasSuffix(setAside(9_000)))
            #expect(SpendItemFactory().item(for: gift).setAsideText == nil)
        }
    }
    
    @Test func onlyReceivedMoneyIsSigned() throws {
        let usage = try Usage()
        
        usage.run {
            let money = Formatters.current.money
            let statuses: [IncomeStatus] = [.received, .receivedOther, .expected, .skipped, .missed]
            let signed = money.signedStrings(500, code: "RUB")
            let plain = money.trimmedStrings(500, code: "RUB")
            
            #expect(statuses.map { IncomeItemFactory().amount(of: entry($0, 500)) } == [signed, signed, plain, plain, plain])
            #expect(IncomeItemFactory().amount(of: entry(.expected, nil)) == .unpriced)
        }
    }
    
    // MARK: - Helpers
    
    private func due(on day: String) -> String {
        DuePeriod(from: Usage.now, to: Fixture.day(day)).shortTitle
    }
    
    private func setAside(_ amount: Decimal) -> String {
        String(format: L10n("Goals.setAside"), Formatters.current.money.trimmedStrings(amount, code: "RUB").full)
    }
    
    private func entry(_ status: IncomeStatus, _ amount: Decimal?) -> IncomeHistoryEntry {
        IncomeHistoryEntry(date: Usage.today, status: status, amount: amount, currencyCode: "RUB")
    }
}
