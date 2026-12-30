//
//  AssistantContextTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantContextTests {
    private let today = Fixture.moment("2026-12-15", 15)
    
    private func names(_ refs: [AIItemRef]?) -> [String] {
        refs?.map(\.name) ?? []
    }
    
    private func states(_ refs: [AIItemRef]?) -> [String?] {
        refs?.map(\.state) ?? []
    }
    
    @Test func statesFollowTheScreens() {
        var paused = Fixture.payment(name: "Paused")
        paused.togglePause(today: Fixture.day("2026-12-10"))
        let ended = Fixture.payment(name: "Ended", last: "2026-11-15")
        var restingPlan = Fixture.plan("Resting")
        restingPlan.togglePause(today: Fixture.day("2026-12-01"))
        let saving = Goal(name: "Saving", currencyCode: "RUB", target: 1_000)
        let reached = Goal(name: "Reached", currencyCode: "RUB", target: 100)
        let late = Goal(name: "Late", currencyCode: "RUB", target: 1_000, deadline: Fixture.day("2026-11-30"))
        let done = Goal(name: "Done", currencyCode: "RUB", target: 1_000, completedAt: Fixture.day("2026-12-01"))
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let overdue = Debt(name: "Overdue", kind: .lent, amount: 1_000, currencyCode: "RUB", dueDate: Fixture.day("2026-12-01"))
        let repaid = Debt(name: "Repaid", amount: 100, currencyCode: "RUB")
        let snapshot = AssistantSnapshot.reading(
            payments: [Fixture.payment(name: "Active", kind: .expense), paused, ended],
            plans: [Fixture.plan("Salary"), restingPlan],
            goals: [saving, reached, late, done],
            moves: [GoalMove(goalID: reached.id, amount: 100, currencyCode: "RUB")],
            debts: [loan, overdue, repaid],
            debtPayments: [repaid.id: [DebtPayment(debtID: repaid.id, amount: 100, currencyCode: "RUB")]],
            assets: [Asset(name: "Flat", currencyCode: "RUB", category: .realEstate)]
        )
        let context = AssistantContext.build(snapshot).context
        
        #expect(states(context.payments) == ["active", "paused", "ended"])
        #expect(context.payments?.map(\.kind) == ["bill", "subscription", "subscription"])
        #expect(states(context.plans) == ["active", "paused"])
        #expect(states(context.goals) == ["saving", "reached", "overdue", "completed"])
        #expect(states(context.debts) == ["repaying", "overdue", "repaid"])
        #expect(context.debts?.map(\.kind) == ["borrowed", "lent", "borrowed"])
        #expect(context.assets?.map(\.category) == ["realEstate"])
        #expect(context.today == "2026-12-15")
    }
    
    @Test func categoriesCarryTheWordsOfTheirKindsAndCountFromOne() {
        let rent = PaymentCategory(kind: .expense, sortOrder: 0)
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let salary = PaymentCategory(kind: .income, sortOrder: 0)
        let music = PaymentCategory(kind: .subscription, sortOrder: 0)
        let built = AssistantContext.build(.reading(
            categories: [music, rent, food, salary],
            categoryNames: [rent.id: "Rent", food.id: "Food", salary.id: "Salary", music.id: "Music"]
        ))
        
        #expect(built.context.categories == [
            AICategory(i: 1, name: "Food", kind: "one_time"),
            AICategory(i: 2, name: "Salary", kind: "income"),
            AICategory(i: 3, name: "Music", kind: "subscription"),
            AICategory(i: 4, name: "Rent", kind: "bill")
        ])
        #expect(built.maps.categories == [1: food.id, 2: salary.id, 3: music.id, 4: rent.id])
    }
    
    @Test func listsAreCappedAndNumbersStayUnique() {
        let payments = (0..<250).map { Fixture.payment(name: "Payment \($0)") }
        let built = AssistantContext.build(.reading(payments: payments))
        
        #expect(built.context.payments?.count == 200)
        #expect(built.context.payments?.map(\.i) == Array(1...200))
        #expect(built.maps.payments.count == 200)
        #expect(built.maps.payments[200] == payments[199].id)
    }
    
    @Test func namesAreCleanedAndEmptyNamesSkipped() {
        let long = String(repeating: "ю", count: 80)
        let payments = [
            Fixture.payment(name: "  Netflix\nPremium  "),
            Fixture.payment(name: " \n "),
            Fixture.payment(name: long),
            Fixture.payment(name: "Spotify")
        ]
        let built = AssistantContext.build(.reading(payments: payments))
        
        #expect(names(built.context.payments) == ["Netflix Premium", AIText.clean(long, limit: Metrics.nameLimit), "Spotify"])
        #expect(names(built.context.payments)[1].utf16.count == Metrics.nameLimit)
        #expect(built.context.payments?.map(\.i) == [1, 2, 3])
        #expect(built.maps.payments == [1: payments[0].id, 2: payments[2].id, 3: payments[3].id])
    }
    
    @Test func mapsInvertTheNumbers() {
        let goals = [Goal(name: "Trip", currencyCode: "RUB"), Goal(name: "", currencyCode: "RUB"), Goal(name: "Car", currencyCode: "USD")]
        let debts = [Debt(name: "Loan", amount: 10, currencyCode: "RUB")]
        let plans = [Fixture.plan("Salary"), Fixture.plan("Rent")]
        let assets = [Asset(name: "Flat", currencyCode: "RUB")]
        let built = AssistantContext.build(.reading(plans: plans, goals: goals, debts: debts, assets: assets))
        
        for ref in built.context.goals ?? [] {
            #expect(goals.first { $0.id == built.maps.goals[ref.i] }?.name == ref.name)
        }
        #expect(built.maps.goals == [1: goals[0].id, 2: goals[2].id])
        #expect(built.maps.plans == [1: plans[0].id, 2: plans[1].id])
        #expect(built.maps.debts == [1: debts[0].id])
        #expect(built.maps.assets == [1: assets[0].id])
        #expect(built.context.payments == nil)
    }
    
    @Test func contextCarriesNoAmountsDatesOrCurrencies() throws {
        let netflix = Fixture.payment(name: "Netflix", amount: Decimal(string: "12.99"), code: "USD", first: "2025-03-07")
        let goal = Goal(name: "Trip", currencyCode: "EUR", target: 4_321, deadline: Fixture.day("2027-08-09"))
        let debt = Debt(name: "Loan", amount: 7_654, currencyCode: "GEL", dueDate: Fixture.day("2027-05-06"))
        let asset = Asset(name: "Flat", amount: 98_765, currencyCode: "CHF")
        let built = AssistantContext.build(.reading(name: "Анна", payments: [netflix], plans: [Fixture.plan("Salary", amount: 5_555)], goals: [goal], debts: [debt], assets: [asset]))
        let json = String(decoding: try JSONEncoder().encode(built.context), as: UTF8.self)
        
        for forbidden in ["12.99", "USD", "EUR", "GEL", "CHF", "RUB", "4321", "7654", "98765", "5555", "2025-03-07", "2027"] {
            #expect(!json.contains(forbidden))
        }
        #expect(json.contains("\"today\":\"2026-12-15\""))
        #expect(built.context.name == "Анна")
    }
    
    @Test func nameIsCleanedOrOmitted() {
        #expect(AssistantContext.build(.reading(name: "  Анна\n")).context.name == "Анна")
        #expect(AssistantContext.build(.reading(name: " \n")).context.name == nil)
        #expect(AssistantContext.build(.reading()).context.name == nil)
        #expect(AssistantContext.build(.reading(name: String(repeating: "я", count: 40))).context.name?.utf16.count == AuthValidator.maxNameLength)
    }
}
