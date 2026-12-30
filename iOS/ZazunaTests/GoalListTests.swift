//
//  GoalListTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct GoalListTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func reachedGoalsComeFirstThenTheNearestDeadline() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Машина", target: 500_000, saved: 50_000, minutesAgo: 3)
        _ = try usage.goal("Отпуск", target: 100_000, saved: 20_000, deadline: "2027-03-28", minutesAgo: 2)
        _ = try usage.goal("Часы", target: 10_000, saved: 10_000, minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        let targets = money.roundedStrings(Decimal(610_000), code: "RUB").full
        
        #expect(list.items.map(\.goal.name) == ["Часы", "Отпуск", "Машина"])
        #expect(list.header.amount == money.roundedStrings(Decimal(80_000), code: "RUB"))
        #expect(list.captionText == String(format: L10n("Goals.of"), targets))
        #expect(list.needText == PaceFormatter().need([20_000], code: "RUB"))
    }
    
    @Test func aGoalWithoutATargetHidesTheSumOfTargets() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Отпуск", target: 100_000, saved: 20_000, minutesAgo: 2)
        _ = try usage.goal("Мечта", saved: 5_000, minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        
        #expect(list.captionText == list.header.title)
        #expect(list.needText == nil)
        #expect(list.header.amount == money.roundedStrings(Decimal(25_000), code: "RUB"))
    }
    
    @Test func aChosenGoalStaysAloneOnTheScreen() throws {
        let usage = try Usage.premium()
        let car = try usage.goal("Машина", target: 500_000, saved: 50_000, minutesAgo: 3)
        _ = try usage.goal("Отпуск", target: 100_000, saved: 20_000, deadline: "2027-03-28", minutesAgo: 2)
        _ = try usage.goal("Часы", completed: "2026-10-01", minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        let target = money.roundedStrings(Decimal(500_000), code: "RUB").full
        
        #expect(list.completedItems.count == 1)
        
        list.focus.id = car.id.uuidString
        
        #expect(list.items.map(\.goal.name) == ["Машина"])
        #expect(list.completedItems.isEmpty)
        #expect(list.header.amount == money.roundedStrings(Decimal(50_000), code: "RUB"))
        #expect(list.captionText == String(format: L10n("Goals.of"), target))
        #expect(list.needText == nil)
        
        _ = try usage.goal("Ремонт")
        list.revealLastAdded()
        
        #expect(list.focus.id == nil)
        #expect(list.items.count == 3)
    }
    
    @Test func completedGoalsAreNewestFirst() throws {
        let usage = try Usage()
        _ = try usage.goal("Часы", completed: "2026-10-01", minutesAgo: 3)
        _ = try usage.goal("Отпуск", completed: "2026-11-20", minutesAgo: 2)
        _ = try usage.goal("Телефон", completed: "2026-11-05", minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        
        #expect(list.completedItems.map(\.goal.name) == ["Отпуск", "Телефон", "Часы"])
        #expect(list.items.isEmpty)
        #expect(!list.hasActiveGoals)
        #expect(list.hasGoals)
    }
    
    @Test func aLockedGoalShowsNoMoneyAndIsLeftOutOfTheSum() throws {
        let usage = try Usage()
        let trip = try usage.goal("Отпуск", target: 100_000, saved: 20_000, minutesAgo: 2)
        _ = try usage.goal("Машина", target: 500_000, saved: 50_000, minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        
        #expect(list.items.map(\.goal.name) == ["Отпуск"])
        #expect(list.lockedItems.map(\.goal.name) == ["Машина"])
        #expect(list.lockedItems.map(\.savedAmount) == [0])
        #expect(list.header.amount == money.roundedStrings(Decimal(20_000), code: "RUB"))
        
        #expect(usage.run { list.actions.complete(trip) })
        
        #expect(list.items.map(\.goal.name) == ["Машина"])
        #expect(list.items.map(\.savedAmount) == [50_000])
        #expect(list.lockedItems.isEmpty)
    }
    
    @Test func aGoalWithoutARateIsLeftOutAndCounted() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Отпуск", saved: 20_000, minutesAgo: 2)
        _ = try usage.goal("Батуми", saved: 100, code: "GEL", minutesAgo: 1)
        let list = usage.run { GoalListViewModel() }
        
        #expect(list.header.amount == money.roundedStrings(Decimal(20_000), code: "RUB"))
        #expect(list.header.notes == [CostSummary.excludedText(count: 1)].compactMap(\.self))
    }
    
    @Test func theDayAfterTheDeadlineAGoalIsOverdue() throws {
        let usage = try Usage()
        _ = try usage.goal("Отпуск", target: 100_000, saved: 20_000, deadline: "2026-11-28")
        let list = usage.run { GoalListViewModel() }
        
        #expect(list.items.map(\.status) == [.saving])
        #expect(list.needText == PaceFormatter().need([80_000], code: "RUB"))
        
        usage.run(at: Fixture.moment("2026-11-29", 9)) { list.refreshToday() }
        
        #expect(list.items.map(\.status) == [.overdue])
        #expect(list.needText == nil)
    }
}
