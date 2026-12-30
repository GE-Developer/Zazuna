//
//  ReviewBuilderTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ReviewBuilderTests {
    private var categories: [PaymentCategory] {
        [
            PaymentCategory(id: food, kind: .spending, sortOrder: 0),
            PaymentCategory(id: taxi, kind: .spending, sortOrder: 1),
            PaymentCategory(id: rent, kind: .expense, sortOrder: 0)
        ]
    }
    
    private var names: [UUID: String] {
        [food: "Food", taxi: "Taxi", rent: "Rent"]
    }
    
    private let food = UUID()
    private let taxi = UUID()
    private let rent = UUID()
    private let november = Fixture.day("2026-11-01")
    private let spends: [Spend]
    private let incomes: [Spend]
    
    init() {
        spends = [
            Fixture.record(.spending, 600, on: "2026-11-02", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 300, on: "2026-11-03", note: "Bolt", categoryID: taxi),
            Fixture.record(.spending, 100, on: "2026-11-04", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 50, on: "2026-11-05", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 500, on: "2026-10-10", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 300, on: "2026-09-10", note: "Nikora", categoryID: food)
        ]
        incomes = [
            Fixture.record(.income, 3_000, on: "2026-11-01", note: "Salary"),
            Fixture.record(.income, 2_000, on: "2026-09-11", note: "Salary")
        ]
    }
    
    private func money(_ amount: Decimal, _ code: String = Usage.baseCode) -> FactValue {
        .money(MoneyValue(amount: amount, code: code))
    }
    
    private func fact(_ label: String, row: Int? = nil, in section: ResultSection) -> FactValue? {
        section.facts.first { $0.label == label && $0.row == row }?.value
    }
    
    private func row(_ name: String, _ code: String, in section: ResultSection) -> Int? {
        section.rows.firstIndex { $0.name == name && $0.codes.first == code }
    }
    
    private func review(_ month: String, snapshot: AssistantSnapshot) -> ToolOutput {
        ReviewTool().run(AssistantOp(kind: .review, month: month), maps: ContextMaps(), snapshot: snapshot)
    }
    
    private func month(of output: ToolOutput) -> String? {
        guard case .review(let card)? = output.cards.first else { return nil }
        return card.month
    }
    
    @Test func reviewSpendingEqualsDynamicsOutgoing() {
        let netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-09-20")
        var flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-09-01")
        flat.categoryID = rent
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, payments: [netflix, flat], spends: spends, incomes: incomes)
        let builder = ReviewBuilder(snapshot: snapshot)
        let flows = CashflowCalculator(calendar: Fixture.calendar).months(
            payments: [netflix, flat],
            spends: spends,
            incomes: incomes,
            categories: categories,
            today: snapshot.today,
            baseCode: Usage.baseCode
        ) { Usage.toBase($0, $1) }
        let flow = flows.first { $0.start == november }
        let section = builder.section(of: november, history: builder.months())
        let card = builder.card(of: november, history: builder.months())
        
        #expect(fact("spending", in: section) == flow.map { money($0.outgoing.amount) })
        #expect(fact("spending", in: section) == money(Decimal(1_050 + 900 + 30_000)))
        #expect(fact("income", in: section) == money(3_000))
        #expect(card.months.last?.outgoing == flow?.outgoing.amount)
        #expect(card.months.last?.income == Decimal(3_000))
        #expect(card.months.map(\.start) == ["2026-06", "2026-07", "2026-08", "2026-09", "2026-10", "2026-11"])
        #expect(card.month == "2026-11")
        #expect(card.day == "2026-12-15")
    }
    
    @Test func categoryFactsEqualTheCardRows() {
        var flat = Fixture.payment(name: "Flat", kind: .expense, amount: 700, first: "2026-09-01")
        flat.categoryID = rent
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, payments: [flat], spends: spends, incomes: incomes)
        let builder = ReviewBuilder(snapshot: snapshot)
        let section = builder.section(of: november, history: builder.months())
        let amounts = builder.card(of: november, history: builder.months()).months.last?.amounts ?? []
        
        for (name, id, kind) in [("Food", food, CategoryKind.spending), ("Rent", rent, .expense), ("Taxi", taxi, .spending)] {
            let card = amounts.first { $0.categoryID == id && $0.kind == kind }?.amount
            #expect(fact("total", row: row(name, "category", in: section), in: section) == card.map { money($0) })
        }
        #expect(section.opLine.hasPrefix("review: spending is everything that went out, subscriptions and bills included; top \(AssistantResults.handles(of: [0, 1, 2])) by total, high to low"))
        #expect(section.rows.prefix(3).map(\.name) == ["Food", "Rent", "Taxi"])
    }
    
    @Test func notableItemsAndTheUsualMonthAreFacts() {
        var netflix = Fixture.payment(name: "Netflix", amount: 30, first: "2026-12-10")
        netflix.pastPrices = [PastPrice(amount: 25, end: Fixture.day("2026-12-10"))]
        let twin = Fixture.payment(name: "netflix", amount: 30, first: "2026-12-12")
        let flat = Fixture.payment(name: "Rent", kind: .expense, amount: 1_200, first: "2026-12-01")
        let trip = Goal(name: "Trip", currencyCode: "EUR", target: 2_000, deadline: Fixture.day("2027-08-15"))
        let moves = [
            GoalMove(goalID: trip.id, kind: .deposit, amount: 450, currencyCode: "EUR", day: Fixture.day("2026-11-01")),
            GoalMove(goalID: trip.id, kind: .withdrawal, amount: 50, currencyCode: "EUR", day: Fixture.day("2026-11-20"))
        ]
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, payments: [netflix, twin, flat], goals: [trip], moves: moves, spends: spends, incomes: incomes)
        let output = review("2026-11", snapshot: snapshot)
        let section = output.section ?? ResultSection(opLine: "", rows: [], facts: [])
        let foodRow = row("Food", "category", in: section)
        let biggest = row("Nikora", "one-time expense", in: section)
        let place = row("Nikora", "place", in: section)
        let payment = row("Netflix", "subscription", in: section)
        let goal = row("Trip", "goal", in: section)
        
        #expect(fact("month", in: section) == .month("2026-11"))
        #expect(fact("spending", in: section) == money(1_050))
        #expect(fact("income", in: section) == money(3_000))
        #expect(fact("records", in: section) == .count(5))
        #expect(fact("income above spending by", in: section) == money(1_950))
        #expect(fact("usual month spending, average of September and October", in: section) == money(400))
        #expect(fact("spending above a usual month by", in: section) == money(650))
        #expect(fact("spending against a usual month, times", in: section) == .ratio(Decimal(string: "2.63")!))
        #expect(fact("usual month income, average of September and October", in: section) == money(1_000))
        #expect(fact("total", row: foodRow, in: section) == money(750))
        #expect(fact("share of spending", row: foodRow, in: section) == .percent(71))
        #expect(fact("above a usual month by", row: foodRow, in: section) == money(350))
        #expect(fact("biggest one-time expense", row: biggest, in: section) == money(600))
        #expect(fact("times, the most frequent place", row: place, in: section) == .count(3))
        #expect(fact("total at the most frequent place", row: place, in: section) == money(750))
        #expect(fact("active subscriptions and bills", in: section) == .count(3))
        #expect(fact("average cost a month in total, active subscriptions and bills", in: section) == money(1_260))
        #expect(fact("price before", row: payment, in: section) == money(25))
        #expect(fact("price now", row: payment, in: section) == money(30))
        #expect(fact("price above the previous price by", row: payment, in: section) == money(5))
        #expect(fact("price changed on", row: payment, in: section) == .day("2026-12-10"))
        #expect(fact("possible double charge, times listed", row: payment, in: section) == .count(2))
        #expect(fact("saved so far", row: goal, in: section) == money(400, "EUR"))
        #expect(fact("target", row: goal, in: section) == money(2_000, "EUR"))
        #expect(fact("left", row: goal, in: section) == money(1_600, "EUR"))
        #expect(fact("need a month", row: goal, in: section) == money(200, "EUR"))
        #expect(fact("put aside a month lately", row: goal, in: section) == money(150, "EUR"))
        #expect([biggest, place, payment, goal].allSatisfy { $0 != nil })
        #expect(section.opLine.hasSuffix("notable " + AssistantResults.handles(of: [biggest, place, payment, goal].compactMap(\.self))))
    }
    
    @Test func endedAndPausedPaymentsAreNotActive() {
        let netflix = Fixture.payment(name: "Netflix", amount: 30, first: "2026-12-10")
        let gym = Fixture.payment(name: "Gym", amount: 50, first: "2026-01-10", last: "2026-11-10")
        var music = Fixture.payment(name: "Music", amount: 20, first: "2026-01-12")
        music.pauses = [PausePeriod(start: Fixture.day("2026-12-15"))]
        let builder = ReviewBuilder(snapshot: .reading(categories: categories, categoryNames: names, payments: [netflix, gym, music], spends: spends))
        let section = builder.section(of: november, history: builder.months())
        
        #expect(fact("active subscriptions and bills", in: section) == .count(1))
        #expect(fact("average cost a month in total, active subscriptions and bills", in: section) == money(30))
    }
    
    @Test func anOlderMonthTellsOnlyWhatHappenedInIt() throws {
        var netflix = Fixture.payment(name: "Netflix", amount: 40, first: "2026-09-10")
        netflix.pastPrices = [PastPrice(amount: 25, end: Fixture.day("2026-10-10")), PastPrice(amount: 30, end: Fixture.day("2026-12-10"))]
        var spotify = Fixture.payment(name: "Spotify", amount: 20, first: "2026-09-05")
        spotify.pastPrices = [PastPrice(amount: 10, end: Fixture.day("2026-11-01"))]
        let twin = Fixture.payment(name: "netflix", amount: 30, first: "2026-09-12")
        let trip = Goal(name: "Trip", currencyCode: "RUB", target: 2_000, deadline: Fixture.day("2027-08-15"))
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, payments: [netflix, spotify, twin], goals: [trip], spends: spends, incomes: incomes)
        let october = try #require(review("2026-10", snapshot: snapshot).section)
        let last = try #require(review("2026-11", snapshot: snapshot).section)
        let payment = row("Netflix", "subscription", in: october)
        let biggest = row("Nikora", "one-time expense", in: october)
        
        #expect(fact("price before", row: payment, in: october) == money(25))
        #expect(fact("price now", row: payment, in: october) == money(30))
        #expect(fact("price changed on", row: payment, in: october) == .day("2026-10-10"))
        #expect(october.opLine.hasSuffix("notable " + AssistantResults.handles(of: [biggest, payment].compactMap(\.self))))
        #expect(row("Spotify", "subscription", in: october) == nil)
        #expect(row("Trip", "goal", in: october) == nil)
        #expect(!october.facts.contains { $0.label.contains("double charge") || $0.label.contains("active subscriptions") })
        
        #expect(fact("price now", row: row("Netflix", "subscription", in: last), in: last) == money(40))
        #expect(fact("possible double charge, times listed", row: row("Netflix", "subscription", in: last), in: last) == .count(2))
        #expect(row("Spotify", "subscription", in: last) != nil)
        #expect(row("Trip", "goal", in: last) != nil)
    }
    
    @Test func moneySetAsideFromAnIncomeIsCountedInItsMonth() {
        let salary = incomes[0]
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let moves = [
            GoalMove(goalID: trip.id, incomeID: salary.id, amount: 1_200, currencyCode: "RUB", day: Fixture.day("2026-12-03")),
            GoalMove(goalID: trip.id, amount: 500, currencyCode: "RUB", day: Fixture.day("2026-11-10"))
        ]
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, goals: [trip], moves: moves, spends: spends, incomes: incomes)
        let builder = ReviewBuilder(snapshot: snapshot)
        let months = builder.months()
        
        #expect(months.map(\.setAside) == [0, 0, 1_200, 0])
        #expect(builder.card(of: november, history: months).months.last?.setAside == Decimal(1_200))
        #expect(fact("set aside for goals from the month's income", in: builder.section(of: november, history: months)) == money(1_200))
    }
    
    @Test func oneEarlierMonthIsNamedAndMonthsWithIncomeOnlyDoNotCount() {
        let september = Fixture.record(.income, 2_000, on: "2026-09-11", note: "Salary")
        let october = Fixture.record(.spending, 400, on: "2026-10-10", categoryID: food)
        let exact = Fixture.record(.spending, Decimal(string: "600.4")!, on: "2026-11-02", categoryID: food)
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: [october, exact], incomes: [september])
        let builder = ReviewBuilder(snapshot: snapshot)
        let section = builder.section(of: november, history: builder.months())
        let foodRow = row("Food", "category", in: section)
        
        #expect(fact("spending", in: section) == money(600))
        #expect(fact("spending in October", in: section) == money(400))
        #expect(fact("spending above October by", in: section) == money(200))
        #expect(fact("spending against October, times", in: section) == .ratio(Decimal(string: "1.5")!))
        #expect(fact("above October by", row: foodRow, in: section) == money(200))
        #expect(!section.facts.contains { $0.label.contains("usual") })
    }
    
    @Test func moneyWithoutACategoryIsToldInFullWords() {
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: [
            Fixture.record(.spending, 300, on: "2026-11-02", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 100, on: "2026-11-03", note: "Kiosk")
        ])
        let builder = ReviewBuilder(snapshot: snapshot)
        let section = builder.section(of: november, history: builder.months())
        
        #expect(fact("one-time without a category, total", in: section) == money(100))
        #expect(fact("one-time without a category, share of spending", in: section) == .percent(25))
    }
    
    @Test func aFirstMonthHasNoUsualMonth() {
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: [Fixture.record(.spending, 100, on: "2026-11-02", categoryID: food)])
        let builder = ReviewBuilder(snapshot: snapshot)
        let section = builder.section(of: november, history: builder.months())
        
        #expect(section.facts.map(\.label) == ["month", "spending", "records", "total", "share of spending", "biggest one-time expense"])
        #expect(section.rows == [ResultRow(name: "Food", codes: ["category", "one-time"]), ResultRow(name: "", codes: ["one-time expense", "Food"])])
    }
    
    @Test func aMonthWithoutRecordsGivesAnEmptyCard() {
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: spends.filter { $0.day != Fixture.day("2026-10-10") }, incomes: incomes)
        let output = review("2026-10", snapshot: snapshot)
        
        #expect(output.isEmpty)
        #expect(output.cards == [.review(ReviewCard(month: "2026-10", day: "2026-12-15", baseCode: Usage.baseCode))])
    }
    
    @Test func theCurrentMonthBecomesSoFar() {
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: spends + [Fixture.record(.spending, 70, on: "2026-12-03", categoryID: taxi)])
        let output = review("2026-12", snapshot: snapshot)
        guard case .search(let card)? = output.cards.first else {
            Issue.record("expected a search card")
            return
        }
        
        #expect(card.query == SearchQuery(group: .category, preset: .thisMonth))
        #expect(card.total == Decimal(70))
        #expect(card.groups.map(\.label) == ["Taxi"])
    }
    
    @Test func aNamedMonthStaysTheAskedOneAndOnlyTheDefaultMovesToTheFirstRecords() {
        let snapshot = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: spends, incomes: incomes)
        let young = AssistantSnapshot.reading(categories: categories, categoryNames: names, spends: [Fixture.record(.spending, 70, on: "2026-12-03", categoryID: taxi)])
        let early = review("2024-01", snapshot: snapshot)
        
        #expect(early.isEmpty)
        #expect(month(of: early) == "2024-01")
        #expect(!review("", snapshot: snapshot).isEmpty)
        #expect(month(of: review("", snapshot: snapshot)) == "2026-11")
        #expect(month(of: review("2026-11", snapshot: young)) == "2026-11")
        #expect(month(of: review("", snapshot: young)) == nil)
        #expect(!review("", snapshot: young).isEmpty)
    }
}
