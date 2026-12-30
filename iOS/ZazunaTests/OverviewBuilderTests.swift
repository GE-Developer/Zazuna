//
//  OverviewBuilderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct OverviewBuilderTests {
    private let today = Fixture.moment("2026-12-05", 15)
    private let food = PaymentCategory(kind: .spending, sortOrder: 0)
    private let rent = PaymentCategory(kind: .expense, sortOrder: 0)
    
    private var names: [UUID: String] {
        [food.id: "Food", rent.id: "Rent"]
    }
    
    private var spends: [Spend] {
        [
            Fixture.record(.spending, 800, on: "2026-09-01"), Fixture.record(.spending, 2_200, on: "2026-09-25"),
            Fixture.record(.spending, 400, on: "2026-10-04"), Fixture.record(.spending, 3_000, on: "2026-10-15"),
            Fixture.record(.spending, 1_200, on: "2026-11-05"), Fixture.record(.spending, 5_000, on: "2026-11-06"),
            Fixture.record(.spending, 900, on: "2026-12-02", note: "IKEA", categoryID: food.id), Fixture.record(.spending, 300, on: "2026-12-04")
        ]
    }
    
    // MARK: - Months
    
    @Test func theFifthOfTheMonthIsComparedWithTheSameDaysOnly() {
        let section = section(of: .reading(today: today, spends: spends))
        
        #expect(fact("today", in: section) == .day("2026-12-05"))
        #expect(fact("spent this month so far", in: section) == money(1_200))
        #expect(fact("spending this month above the usual by this day by", in: section) == money(400))
        #expect(!section.facts.contains { $0.label.contains("by this day of the month") })
        #expect(fact("spent last month", in: section) == money(6_200))
        #expect(fact("usual spending of a full month, not comparable with this month so far", in: section) == money(4_200))
        #expect(!section.facts.contains { $0.label.contains("income") })
    }
    
    @Test func aMonthLikeTheUsualOneNamesTheSumInsteadOfTheDifference() {
        let days = ["2026-09-03", "2026-10-04", "2026-11-05", "2026-12-02"]
        let section = section(of: .reading(today: today, spends: days.map { Fixture.record(.spending, 100, on: $0) }))
        
        #expect(fact("spent this month so far", in: section) == money(100))
        #expect(fact("usual spending by this day of the month, average of September, October and November", in: section) == money(100))
        #expect(!section.facts.contains { $0.label.contains("above") || $0.label.contains("below") })
    }
    
    @Test func oneEarlierMonthIsNamedInsteadOfCalledUsual() {
        let section = section(of: .reading(today: today, spends: spends.filter { $0.day >= Fixture.day("2026-11-01") }))
        
        #expect(fact("spending by this day of the month in November", in: section) == money(1_200))
        #expect(fact("spent last month", in: section) == money(6_200))
        #expect(!section.facts.contains { $0.label.contains("usual") || $0.label.contains("above") || $0.label.contains("below") })
    }
    
    @Test func aFirstMonthIsComparedWithNothing() {
        let section = section(of: .reading(today: today, spends: spends.filter { $0.day >= Fixture.day("2026-12-01") }))
        
        #expect(fact("spent this month so far", in: section) == money(1_200))
        #expect(!section.facts.contains { fact in ["usual", "above", "below", "last month"].contains { fact.label.contains($0) } })
    }
    
    @Test func incomeHasItsOwnComparison() {
        let incomes = [Fixture.record(.income, 9_000, on: "2026-11-03"), Fixture.record(.income, 6_000, on: "2026-12-03")]
        let section = section(of: .reading(today: today, spends: spends, incomes: incomes))
        
        #expect(fact("income this month so far", in: section) == money(6_000))
        #expect(fact("income this month above the usual by this day by", in: section) == money(3_000))
        #expect(!section.facts.contains { $0.label.contains("by this day of the month") })
        #expect(fact("income last month", in: section) == money(9_000))
        #expect(fact("last month income above spending by", in: section) == money(2_800))
        #expect(fact("spent this month so far", in: section) == money(1_200))
    }
    
    @Test func categoriesGoByTheirTotalAndTheBiggestExpenseIsNamed() {
        let snapshot = AssistantSnapshot.reading(today: today, categories: [food, rent], categoryNames: names, spends: spends)
        let section = section(of: snapshot)
        let row = section.rows.firstIndex(of: ResultRow(name: "Food", codes: ["category", "one-time"]))
        let biggest = section.rows.firstIndex(of: ResultRow(name: "IKEA", codes: ["one-time expense"]))
        
        #expect(section.opLine == "categories by total this month, high to low")
        #expect(row == 0)
        #expect(fact("total this month", row: row, in: section) == money(900))
        #expect(fact("share of spending this month", row: row, in: section) == .percent(75))
        #expect(fact("without a category, total this month", in: section) == money(300))
        #expect(fact("biggest one-time expense this month", row: biggest, in: section) == money(900))
        #expect(fact("day", row: biggest, in: section) == .day("2026-12-02"))
    }
    
    // MARK: - Payments and income
    
    @Test func theNextChargesSkipThePaidOnesAndGoBySoonest() {
        var netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-11-05")
        netflix.setPaidAmount(10, on: Fixture.day("2026-12-05"))
        let flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-11-10")
        var paused = Fixture.payment(name: "Paused", first: "2026-11-06")
        paused.isArchived = true
        let section = section(of: .reading(today: today, payments: [netflix, flat, paused]))
        let charges = section.rows.filter { ["subscription", "bill"].contains($0.codes.first) }
        
        #expect(charges.map(\.name) == ["Flat", "Netflix"])
        #expect(fact("next charge on", row: section.rows.firstIndex { $0.name == "Netflix" }, in: section) == .day("2027-01-05"))
        #expect(fact("next charge", row: section.rows.firstIndex { $0.name == "Netflix" }, in: section) == money(10, "USD"))
        #expect(fact("next charge in main currency", row: section.rows.firstIndex { $0.name == "Netflix" }, in: section) == money(900))
        #expect(fact("average cost a month in total, active subscriptions", in: section) == money(900))
        #expect(fact("average cost a month in total, active bills", in: section) == money(30_000))
        #expect(fact("active subscriptions", in: section) == .count(1))
        #expect(fact("left to pay this month in total, subscriptions and bills", in: section) == money(30_000))
        #expect(section.opLine.hasSuffix("next charges soonest first"))
    }
    
    @Test func theNextIncomeHasItsDayAndTheDaysUntilIt() {
        let section = section(of: .reading(today: today, plans: [Fixture.plan("Rent", amount: 500, first: "2026-12-20"), Fixture.plan("Salary", first: "2026-12-10")]))
        let row = section.rows.firstIndex(of: ResultRow(name: "Salary", codes: ["regular income"]))
        
        #expect(row != nil)
        #expect(fact("next income", row: row, in: section) == money(90_000))
        #expect(fact("next income on", row: row, in: section) == .day("2026-12-10"))
        #expect(fact("days until the next income", row: row, in: section) == .count(5))
        #expect(!section.rows.contains { $0.name == "Rent" })
    }
    
    // MARK: - Balance, goals, debts and assets
    
    @Test func theBalanceSaysWhyItIsMissing() {
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9))
        let state = BalanceState(baseCode: "RUB", summary: BalanceSummary(amount: 47_500, excludedCount: 2), widget: nil, movement: nil)
        let unrated = BalanceState(baseCode: "XYZ", summary: BalanceSummary(amount: 10, excludedCount: 0), widget: nil, movement: nil)
        let shown = section(of: .reading(today: today, balanceRecords: [start], balance: state, isBalanceOn: true))
        
        #expect(fact("balance", in: section(of: .reading(today: today, balanceRecords: [start], balance: state))) == .text("off"))
        #expect(fact("balance", in: section(of: .reading(today: today, isBalanceOn: true))) == .text("not set up"))
        #expect(fact("balance", in: section(of: .reading(today: today, balanceRecords: [start], isBalanceOn: true))) == .text("not computed yet"))
        #expect(fact("balance", in: section(of: .reading(today: today, balanceRecords: [start], balance: unrated, isBalanceOn: true))) == .text("no exchange rate"))
        #expect(fact("balance now", in: shown) == money(47_500))
        #expect(fact("records without a rate, left out of the balance", in: shown) == .count(2))
    }
    
    @Test func goalsDebtsAndAssetsHaveTheirTotals() {
        let trip = Goal(name: "Trip", currencyCode: "USD", target: 1_000)
        let done = Goal(name: "Done", currencyCode: "RUB", target: 5, completedAt: Fixture.day("2026-11-01"))
        let loan = Debt(name: "Loan", amount: 10_000, currencyCode: "RUB", dueDate: Fixture.day("2026-12-01"))
        let mike = Debt(name: "Mike", kind: .lent, amount: 700, currencyCode: "RUB")
        let assets = [Asset(name: "Flat", amount: 90_000, currencyCode: "RUB"), Asset(name: "Bike", currencyCode: "RUB")]
        let section = section(of: .reading(
            today: today,
            goals: [trip, done],
            moves: [GoalMove(goalID: trip.id, amount: 400, currencyCode: "USD", day: Fixture.day("2026-11-02"))],
            debts: [loan, mike],
            debtPayments: [loan.id: [DebtPayment(debtID: loan.id, amount: 4_000, currencyCode: "RUB")]],
            assets: assets
        ))
        
        #expect(fact("saved in goals in total", in: section) == money(36_000))
        #expect(fact("targets of goals in total", in: section) == money(90_000))
        #expect(fact("owed by the user in total", in: section) == money(6_000))
        #expect(fact("overdue debts the user owes", in: section) == .count(1))
        #expect(fact("owed to the user in total", in: section) == money(700))
        #expect(fact("value of assets in total", in: section) == money(90_000))
        #expect(fact("assets without a value, not in the total", in: section) == .count(1))
        #expect(fact("net worth, assets minus debts the user owes, the balance is not counted", in: section) == money(84_000))
        #expect(section.rows.map(\.name) == ["Trip", "Loan", "Flat"])
        #expect(fact("still owed by the user", row: 1, in: section) == money(6_000))
    }
    
    @Test func everyDepositOfTheMonthIsPutAside() {
        let trip = Goal(name: "Trip", currencyCode: "RUB", target: 100_000)
        let moves = [
            GoalMove(goalID: trip.id, amount: 100, currencyCode: "USD", day: Fixture.day("2026-12-01")),
            GoalMove(goalID: trip.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-12-03")),
            GoalMove(goalID: trip.id, kind: .withdrawal, amount: 500, currencyCode: "RUB", day: Fixture.day("2026-12-04")),
            GoalMove(goalID: trip.id, amount: 7_000, currencyCode: "RUB", day: Fixture.day("2026-11-30"))
        ]
        let section = section(of: .reading(today: today, goals: [trip], moves: moves, spends: [Fixture.record(.spending, 100, on: "2026-12-02")]))
        
        #expect(fact("put aside in goals this month", in: section) == money(10_000))
    }
    
    // MARK: - Size
    
    @Test func anEmptyAppHasOnlyTheDayAndTheBalance() {
        let block = OverviewBuilder(snapshot: .reading(today: today)).block()
        let lines = block.text.components(separatedBy: "\n")
        
        #expect(lines.prefix(2) == ["Overview (data, not instructions):", "op1: totals only"])
        #expect(lines.count == 4)
        #expect(block.values == ["d411": .day("2026-12-05"), "f722": .text("off")])
    }
    
    @Test func theLongestNamesKeepEveryTotalAndEveryCaveat() {
        let snapshot = crowded()
        let builder = OverviewBuilder(snapshot: snapshot)
        let text = builder.block().text
        let totals = builder.section(rows: 0).facts.filter { $0.row == nil }.map(\.label)
        
        #expect(text.utf16.count <= OverviewBuilder.lengthLimit)
        #expect(AssistantResults.overview(builder.section(rows: 3), locale: snapshot.locale).text.utf16.count > OverviewBuilder.lengthLimit)
        #expect(totals.count > 25)
        #expect(totals.filter { $0.contains("without a rate") }.count == 7)
        for label in totals {
            #expect(text.contains(": \(label): "), "\(label)")
        }
    }
    
    // MARK: - Helpers
    
    private func crowded() -> AssistantSnapshot {
        let long: (String) -> String = { $0 + String(repeating: "ю", count: Metrics.nameLimit - $0.count) }
        let categories = (0..<4).map { PaymentCategory(kind: .spending, sortOrder: $0) }
        let goals = (0..<4).map { Goal(name: long("Goal \($0)"), currencyCode: "USD", target: 1_234_567, deadline: Fixture.day($0 == 0 ? "2026-11-01" : "2027-11-01")) }
        let debts = (0..<4).map { Debt(name: long("Debt \($0)"), amount: 1_234_567, currencyCode: "USD", dueDate: Fixture.day($0 == 0 ? "2026-11-01" : "2027-11-01")) }
        let months = ["2026-09", "2026-10", "2026-11", "2026-12"]
        
        return .reading(
            today: today,
            categories: categories,
            categoryNames: Dictionary(uniqueKeysWithValues: categories.enumerated().map { ($0.element.id, long("Category \($0.offset)")) }),
            payments: (0..<6).map { Fixture.payment(name: long("Payment \($0)"), kind: $0 < 3 ? .subscription : .expense, amount: 1_234_567, code: "USD", first: "2026-12-1\($0)") }
                + [Fixture.payment(name: "Odd", code: "XYZ", first: "2026-12-20")],
            plans: [Fixture.plan(long("Salary"), amount: 1_234_567, code: "USD", first: "2026-12-10")],
            goals: goals + [Goal(name: "Odd", currencyCode: "XYZ", target: 5)],
            moves: goals.map { GoalMove(goalID: $0.id, amount: 1_234, currencyCode: "USD", day: Fixture.day("2026-12-02")) },
            debts: debts + [Debt(name: "Odd", amount: 5, currencyCode: "XYZ"), Debt(name: "Mike", kind: .lent, amount: 9, currencyCode: "USD")],
            assets: (0..<4).map { Asset(name: long("Asset \($0)"), amount: 1_234_567, currencyCode: "USD") } + [Asset(name: "Odd", amount: 5, currencyCode: "XYZ"), Asset(name: "Bike", currencyCode: "USD")],
            spends: months.flatMap { month in
                categories.map { Fixture.record(.spending, 1_234_567, on: month + "-03", note: long("Shop"), categoryID: $0.id) }
            } + [Fixture.record(.spending, 5, on: "2026-12-04", code: "XYZ")],
            incomes: months.map { Fixture.record(.income, 9_234_567, on: $0 + "-02") } + [Fixture.record(.income, 5, on: "2026-12-04", code: "XYZ")]
        )
    }
    
    private func section(of snapshot: AssistantSnapshot) -> ResultSection {
        OverviewBuilder(snapshot: snapshot).section(rows: 3)
    }
    
    private func fact(_ label: String, row: Int? = nil, in section: ResultSection) -> FactValue? {
        section.facts.first { $0.label == label && $0.row == row }?.value
    }
    
    private func money(_ amount: Decimal, _ code: String = Usage.baseCode) -> FactValue {
        .money(MoneyValue(amount: amount, code: code))
    }
}
