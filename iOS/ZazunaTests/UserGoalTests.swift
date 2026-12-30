//
//  UserGoalTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct UserGoalTests {
    private func snapshot(_ spend: Spend) -> Spend {
        SpendCalculator().snapshot(of: spend, baseCode: Usage.baseCode, convert: Usage.toBase)
    }
    
    private func goal(_ name: String = "Отпуск", target: Decimal? = 100_000, code: String = "RUB", in usage: Usage, initial: Decimal? = nil) throws -> Goal {
        let goal = Goal(name: name, currencyCode: code, target: target)
        let move = initial.map { GoalMove(goalID: goal.id, amount: $0, currencyCode: code, day: Fixture.day("2026-11-01")) }
        try usage.goals.save(goal, initial: move)
        return goal
    }
    
    private func income(_ amount: Decimal, on day: String, share: Decimal? = nil, to goal: Goal? = nil, in usage: Usage) throws -> Spend {
        let income = snapshot(Fixture.record(.income, amount, on: day))
        let shares = zip([goal].compactMap(\.self), [share].compactMap(\.self)).map { GoalShare(goalID: $0.id, amount: $1) }
        try usage.goalService.save(income: income, shares: shares)
        return income
    }
    
    @Test func goalWithAStartingAmountShowsItAsSaved() throws {
        let usage = try Usage()
        let vacation = try goal(in: usage, initial: 20_000)
        
        let reopened = try usage.reopened()
        let stored = try #require(reopened.goals.goal(id: vacation.id))
        
        #expect(stored.name == "Отпуск")
        #expect(stored.target == 100_000)
        #expect(reopened.goalService.saved(in: stored) == 20_000)
        #expect(reopened.goalService.remaining(of: stored, in: "RUB") == 80_000)
        #expect(reopened.moves.moves(of: vacation.id).count == 1)
    }
    
    @Test func aGoalRowTakesItsNameFromTheIncomeWhileTheIncomeExists() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        let salary = try usage.spend(150_000, on: "2026-11-05", note: "Зарплата", kind: .income)
        _ = try usage.spend(20_000, on: "2026-11-06", note: "Подработка", kind: .income)
        let moves = [salary.id, UUID()].map { id in
            GoalMove(goalID: car.id, incomeID: id, amount: 9_000, currencyCode: "RUB", day: Fixture.day("2026-11-05"))
        }
        
        let rows = usage.run { GoalItemFactory().groups(of: moves, goal: car, today: Usage.today) }.flatMap(\.items)
        
        #expect(rows.map(\.title) == ["Зарплата", GoalMoveKind.deposit.title])
        #expect(rows.map { $0.income?.id } == [salary.id, nil])
    }
    
    @Test func settingAsidePartOfAnIncomeNeverChangesTheIncome() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        let salary = try income(150_000, on: "2026-11-05", share: 30_000, to: car, in: usage)
        
        var reopened = try usage.reopened()
        
        #expect(reopened.goalService.saved(in: car) == 30_000)
        #expect(reopened.moves.parts(ofIncome: salary.id).map(\.amount) == [30_000])
        #expect(try #require(reopened.month("2026-11-15")).income.amount == 150_000)
        
        let stored = try #require(reopened.incomes.spend(id: salary.id))
        try reopened.goalService.save(income: stored, shares: [GoalShare(goalID: car.id, amount: 40_000)])
        reopened = try reopened.reopened()
        
        #expect(reopened.goalService.saved(in: car) == 40_000)
        #expect(reopened.moves.parts(ofIncome: salary.id).count == 1)
        
        try reopened.goalService.save(income: stored, shares: [])
        reopened = try reopened.reopened()
        
        #expect(reopened.goalService.saved(in: car) == 0)
        #expect(reopened.moves.parts(ofIncome: salary.id).isEmpty)
        #expect(try #require(reopened.incomes.spend(id: salary.id)).amount == 150_000)
        #expect(try #require(reopened.month("2026-11-15")).income.amount == 150_000)
    }
    
    @Test func partOfAnIncomeKeepsTheMomentItWasSetAside() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        let moment = Fixture.moment("2026-11-06", 9)
        let salary = try usage.run(at: moment) { try income(150_000, on: "2026-11-05", share: 30_000, to: car, in: usage) }
        
        #expect(try usage.reopened().moves.parts(ofIncome: salary.id).map(\.createdAt) == [moment])
    }
    
    @Test func deletingAGoalKeepsIncomesAsTheDialogPromises() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        let first = try income(150_000, on: "2026-10-05", share: 30_000, to: car, in: usage)
        let second = try income(150_000, on: "2026-11-05", share: 20_000, to: car, in: usage)
        try usage.moves.save(GoalMove(goalID: car.id, amount: 10_000, currencyCode: "RUB", day: Fixture.day("2026-11-10")))
        try usage.goals.delete(car)
        
        #expect(usage.moves.parts(ofIncome: first.id).isEmpty)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.goals.goals.isEmpty)
        #expect(try reopened.stack.count(of: GoalMoveEntity.self) == 0)
        #expect(try #require(reopened.incomes.spend(id: first.id)).amount == 150_000)
        #expect(try #require(reopened.incomes.spend(id: second.id)).amount == 150_000)
        #expect(try #require(reopened.month("2026-10-15")).income.amount == 150_000)
        #expect(try #require(reopened.month("2026-11-15")).income.amount == 150_000)
    }
    
    @Test func deletingAnIncomeTakesItsPartsOutOfTheGoal() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        let first = try income(150_000, on: "2026-10-05", share: 30_000, to: car, in: usage)
        _ = try income(150_000, on: "2026-11-05", share: 20_000, to: car, in: usage)
        try usage.incomes.delete(first)
        
        #expect(usage.goalService.saved(in: car) == 20_000)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.goalService.saved(in: car) == 20_000)
        #expect(try reopened.stack.count(of: GoalMoveEntity.self) == 1)
        #expect(reopened.incomes.allSpends().count == 1)
    }
    
    @Test func everyTimeRuleSetsAsideFromEachSalary() throws {
        let usage = try Usage()
        let car = try goal("Машина", target: 1_000_000, in: usage)
        var salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        salary.goalSplits = [car.id: 10_000]
        try usage.planService.save(salary)
        let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
        
        for day in ["2026-10-05", "2026-11-05"] {
            let date = Fixture.day(day)
            try usage.planService.record(schedule.receipt(for: ExpectedIncome(plan: salary, date: date), today: date))
        }
        
        let reopened = try usage.reopened()
        let incomes = reopened.incomes.allSpends()
        
        #expect(reopened.goalService.saved(in: car) == 20_000)
        #expect(incomes.count == 2)
        #expect(incomes.allSatisfy { $0.amount == 150_000 })
        #expect(incomes.allSatisfy { reopened.moves.parts(ofIncome: $0.id).map(\.amount) == [10_000] })
    }
    
    @Test func ruleStopsSettingAsideOnceTheGoalIsReached() throws {
        let usage = try Usage()
        let gift = try goal("Подарок", target: 15_000, in: usage)
        var salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        salary.goalSplits = [gift.id: 10_000]
        try usage.planService.save(salary)
        let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
        
        for day in ["2026-09-05", "2026-10-05", "2026-11-05"] {
            let date = Fixture.day(day)
            try usage.planService.record(schedule.receipt(for: ExpectedIncome(plan: salary, date: date), today: date))
        }
        
        let reopened = try usage.reopened()
        let parts = reopened.incomes.allSpends()
            .sorted { $0.day < $1.day }
            .map { reopened.moves.parts(ofIncome: $0.id).reduce(Decimal(0)) { $0 + $1.amount } }
        
        #expect(parts == [10_000, 5_000, 0])
        #expect(reopened.goalService.saved(in: gift) == 15_000)
    }
    
    @Test func completingAndRestoringAGoalKeepsItsMoney() throws {
        let usage = try Usage()
        var vacation = try goal(in: usage, initial: 50_000)
        vacation.completedAt = Usage.today
        try usage.goals.save(vacation)
        
        var reopened = try usage.reopened()
        let completed = try #require(reopened.goals.goal(id: vacation.id))
        
        #expect(completed.isCompleted)
        #expect(reopened.goalService.saved(in: completed) == 50_000)
        
        var restored = completed
        restored.completedAt = nil
        try reopened.goals.save(restored)
        reopened = try reopened.reopened()
        
        #expect(try #require(reopened.goals.goal(id: vacation.id)).isCompleted == false)
        #expect(reopened.goalService.saved(in: restored) == 50_000)
    }
    
    @Test func withdrawalReducesSavedAndDeletingItGivesTheMoneyBack() throws {
        let usage = try Usage()
        let vacation = try goal(in: usage, initial: 50_000)
        let withdrawal = GoalMove(goalID: vacation.id, kind: .withdrawal, amount: 20_000, currencyCode: "RUB", day: Fixture.day("2026-11-20"))
        try usage.moves.save(withdrawal)
        
        #expect(try usage.reopened().goalService.saved(in: vacation) == 30_000)
        
        try usage.moves.delete(withdrawal)
        
        #expect(try usage.reopened().goalService.saved(in: vacation) == 50_000)
    }
    
    @Test func goalInAnotherCurrencyKeepsTheRateOfTheDayOfEachPart() throws {
        let usage = try Usage()
        let trip = try goal("Поездка", target: 1_000, code: "USD", in: usage)
        _ = try income(90_000, on: "2026-11-05", share: 9_000, to: trip, in: usage)
        
        let reopened = try usage.reopened()
        let laterRates = GoalService(incomes: reopened.incomes, goals: reopened.goals, moves: reopened.moves) { amount, source, target in
            source == target ? amount : (source == "RUB" ? amount / 100 : amount * 100)
        }
        
        #expect(reopened.goalService.saved(in: trip) == 100)
        #expect(laterRates.saved(in: trip) == 100)
        #expect(reopened.moves.parts(ofIncome: reopened.incomes.allSpends()[0].id).first?.amount == 9_000)
    }
}
