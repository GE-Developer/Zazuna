//
//  AssistantBulkEditTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantBulkEditTests {
    private var maps: ContextMaps {
        ContextMaps(categories: [1: transport.id, 2: fun.id])
    }
    
    private let today = Fixture.moment("2026-12-15", 15)
    private let transport = PaymentCategory(kind: .spending, sortOrder: 0)
    private let fun = PaymentCategory(kind: .subscription, sortOrder: 0)
    
    // MARK: - One Card
    
    @Test func oneCardMovesEveryMatchToACategory() throws {
        let rides = (1...3).map { spend("Taxi", Decimal($0), day: $0) }
        let moved = spend("Taxi", 4, day: 4, categoryID: transport.id)
        let snapshot = snapshot(spends: rides + [moved, spend("Coffee", 5, day: 5)])
        let op = AssistantOp(kind: .edit, type: "spend", all: true, words: ["taxi"], fields: DraftFields(category: 1))
        let card = try #require(bulk(op, in: snapshot))
        
        #expect(card.action == .change)
        #expect(card.rows == rides.reversed().map { WriteTarget(ref: .spend($0.id)) })
        #expect(card.isBulk)
        #expect(card.excluded.isEmpty)
        #expect(card.total == nil)
        #expect(card.proposal?.type == .spend)
        #expect(card.proposal?.categoryID == transport.id)
        #expect(card.query == SearchQuery(intent: .find, kinds: [.spending], words: ["taxi"], preset: .allTime))
    }
    
    @Test func recordsAlreadyThereHaveNoButton() throws {
        let moved = (1...2).map { spend("Taxi", Decimal($0), day: $0, categoryID: transport.id) }
        let op = AssistantOp(kind: .edit, type: "spend", all: true, fields: DraftFields(category: 1))
        let card = try #require(bulk(op, in: snapshot(spends: moved)))
        
        #expect(card.rows.map(\.isAlready) == [true, true])
        #expect(!card.isBulk)
    }
    
    @Test func overTwoHundredTheFirstTwoHundredAreShownWithTheTrueCount() throws {
        let spends = (0..<230).map { index in spend("Taxi", Decimal(index + 1), day: index % 28 + 1) }
        let op = AssistantOp(kind: .edit, type: "spend", all: true, fields: DraftFields(category: 1))
        let card = try #require(bulk(op, in: snapshot(spends: spends)))
        let few = try #require(bulk(op, in: snapshot(spends: Array(spends.prefix(200)))))
        
        #expect(card.rows.count == 200)
        #expect(card.total == 230)
        #expect(card.isBulk)
        #expect(few.rows.count == 200)
        #expect(few.total == nil)
    }
    
    @Test func aReminderIsSetOnSeveralPaymentsAtOnce() throws {
        let payments = [Fixture.payment(name: "Netflix"), Fixture.payment(name: "Spotify"), Fixture.payment(name: "Gym")]
        let numbers = ContextMaps(payments: [1: payments[0].id, 2: payments[1].id])
        let every = AssistantOp(kind: .edit, type: "subscription", all: true, fields: DraftFields(reminder: "one_day"))
        let named = AssistantOp(kind: .edit, type: "subscription", refs: [1, 2], fields: DraftFields(reminder: "none"))
        let snapshot = snapshot(payments: payments)
        let all = try #require(bulk(every, in: snapshot))
        let two = try #require(bulk(named, maps: numbers, in: snapshot))
        
        #expect(all.rows.count == 3)
        #expect(all.proposal?.reminder == .oneDay)
        #expect(two.rows.map(\.ref) == [.payment(payments[0].id), .payment(payments[1].id)])
        #expect(two.proposal?.reminder == ReminderOffset.none)
    }
    
    @Test func aCategoryIsTakenOffEveryMatch() throws {
        let rides = (1...2).map { spend("Taxi", Decimal($0), day: $0, categoryID: transport.id) }
        let op = AssistantOp(kind: .edit, type: "spend", all: true, clear: [.category])
        let proposal = try #require(bulk(op, in: snapshot(spends: rides + [spend("Taxi", 3, day: 3)]))?.proposal)
        
        #expect(proposal.clears == [.category])
        #expect(proposal.applied(to: rides[0]).categoryID == nil)
        #expect(bulk(op, in: snapshot(spends: rides + [spend("Taxi", 3, day: 3)]))?.rows.count == 2)
    }
    
    @Test func aCategoryOfAnotherKindOpensTheListInstead() {
        let rides = (1...2).map { spend("Taxi", Decimal($0), day: $0) }
        let op = AssistantOp(kind: .edit, type: "spend", all: true, fields: DraftFields(category: 2))
        
        #expect(output(op, in: snapshot(spends: rides)).cards == [.link(LinkCard(screen: .oneTime))])
    }
    
    // MARK: - One Card per Record
    
    @Test func anotherFieldGetsACardPerRecordAndNamesTheRest() {
        let rides = (1...7).map { spend("Taxi", Decimal($0), day: $0) }
        let edits = [DraftFields(amount: "50"), DraftFields(title: "Bolt", category: 1)]
        
        for fields in edits {
            let output = output(AssistantOp(kind: .edit, type: "spend", all: true, fields: fields), in: snapshot(spends: rides))
            #expect(targets(of: output) == rides.reversed().prefix(5).map { .spend($0.id) })
            #expect(output.leftOut == 2)
        }
    }
    
    @Test func theOnlyRecordLeftToChangeIsReviewedInItsForm() {
        let ride = spend("Taxi", 1, day: 1)
        let moved = spend("Taxi", 2, day: 2, categoryID: transport.id)
        let output = output(AssistantOp(kind: .edit, type: "spend", all: true, fields: DraftFields(category: 1)), in: snapshot(spends: [ride, moved]))
        
        #expect(targets(of: output) == [.spend(ride.id)])
        #expect(output.leftOut == 0)
    }
    
    // MARK: - Limits
    
    @Test func limitsAreComparedInTheirCurrency() throws {
        let small = spend("Dinner", 8_000, day: 1)
        let large = spend("Hotel", 10_000, day: 2)
        let dollars = Spend(amount: 100, currencyCode: "USD", day: Fixture.day("2026-11-03"), note: "Shoes", createdAt: today)
        let unknown = Spend(amount: 900_000, currencyCode: "XYZ", day: Fixture.day("2026-11-04"), note: "Other", createdAt: today)
        let snapshot = snapshot(spends: [small, large, dollars, unknown])
        let over = try #require(deletion(AssistantOp(kind: .delete, type: "spend", minAmount: "100", currency: "usd"), in: snapshot))
        let under = try #require(deletion(AssistantOp(kind: .delete, type: "spend", maxAmount: "8500"), in: snapshot))
        
        #expect(over.rows.map(\.ref) == [.spend(dollars.id), .spend(large.id)])
        #expect(over.query?.currency == "USD")
        #expect(under.rows.map(\.ref) == [.spend(small.id)])
    }
    
    @Test func limitsNarrowEveryList() {
        let netflix = Fixture.payment(name: "Netflix", amount: 2_000)
        let spotify = Fixture.payment(name: "Spotify", amount: 20, code: "USD")
        let free = Fixture.payment(name: "Radio", amount: nil)
        let salary = Fixture.plan("Salary", amount: 90_000)
        let rent = Fixture.plan("Rent", amount: 30_000)
        let trip = Goal(name: "Trip", currencyCode: "EUR", target: 2_000)
        let bike = Goal(name: "Bike", currencyCode: "RUB", target: 50_000)
        let loan = Debt(name: "Loan", amount: 10_000, currencyCode: "RUB")
        let car = Debt(name: "Car", amount: 9_000, currencyCode: "RUB")
        let flat = Asset(name: "Flat", amount: 100_000, currencyCode: "USD")
        let box = Asset(name: "Box", currencyCode: "RUB")
        let snapshot = AssistantSnapshot.reading(
            today: today,
            payments: [netflix, spotify, free],
            plans: [salary, rent],
            goals: [trip, bike],
            debts: [loan, car],
            debtPayments: [loan.id: [DebtPayment(debtID: loan.id, amount: 9_500, currencyCode: "RUB")]],
            assets: [flat, box]
        )
        let over: (String, String, String) -> [TargetRef]? = { type, amount, code in
            deletion(AssistantOp(kind: .delete, type: type, minAmount: amount, currency: code), in: snapshot)?.rows.map(\.ref)
        }
        
        #expect(over("subscription", "1900", "") == [.payment(netflix.id)])
        #expect(over("subscription", "21", "USD") == [.payment(netflix.id)])
        #expect(deletion(AssistantOp(kind: .delete, type: "subscription", maxAmount: "1900"), in: snapshot)?.rows.map(\.ref) == [.payment(spotify.id)])
        #expect(over("regular_income", "50000", "") == [.plan(salary.id)])
        #expect(over("goal", "60000", "") == [.goal(trip.id)])
        #expect(over("debt", "1000", "") == [.debt(car.id)])
        #expect(over("asset", "1", "EUR") == [.asset(flat.id)])
    }
    
    // MARK: - Emptied Fields
    
    @Test func clearedFieldsAreProposedOnlyWhenTheyHoldSomething() throws {
        var netflix = Fixture.payment(name: "Netflix", last: "2027-01-15")
        netflix.purpose = "Family"
        let numbers = ContextMaps(payments: [1: netflix.id])
        let op = AssistantOp(
            kind: .edit,
            type: "subscription",
            ref: 1,
            clear: [.note, .amount, .category, .endDate, .deadline],
            fields: DraftFields(amount: "120")
        )
        let card = try #require(change(op, maps: numbers, in: snapshot(payments: [netflix])))
        let proposal = try #require(card.proposal)
        let changed = proposal.applied(to: netflix)
        
        #expect(proposal.clears == [.note, .endDate])
        #expect(card.lines.map(\.field) == [.record(.amount), .record(.note), .record(.endDate)])
        #expect(card.lines.map { $0.after == nil } == [false, true, true])
        #expect(card.lines[1].before == .text("Family"))
        #expect(changed.purpose.isEmpty)
        #expect(changed.lastBillDate == nil)
        #expect(changed.amount == 120)
    }
    
    @Test func everyKindClearsItsOwnFields() throws {
        let taxi = spend("Taxi", 5, day: 1, categoryID: transport.id)
        let trip = Goal(name: "Trip", currencyCode: "EUR", target: 2_000, deadline: today)
        let loan = Debt(name: "Loan", amount: 100, currencyCode: "USD", dueDate: today, note: "Bank")
        let flat = Asset(name: "Flat", amount: 100, currencyCode: "USD", note: "City")
        let numbers = ContextMaps(goals: [1: trip.id], debts: [1: loan.id], assets: [1: flat.id])
        let snapshot = AssistantSnapshot.reading(today: today, categories: [transport], goals: [trip], debts: [loan], assets: [flat], spends: [taxi])
        let cleared: (String, Int) -> DraftPayload? = { type, ref in
            let op = AssistantOp(kind: .edit, type: type, ref: ref, clear: [.note, .amount, .category, .endDate, .deadline, .dueDate])
            return change(op, maps: numbers, in: snapshot)?.proposal
        }
        let spend = try #require(cleared("spend", 0)).applied(to: taxi)
        let goal = try #require(cleared("goal", 1)).applied(to: trip)
        let debt = try #require(cleared("debt", 1)).applied(to: loan)
        let asset = try #require(cleared("asset", 1)).applied(to: flat)
        
        #expect(spend.note.isEmpty)
        #expect(spend.categoryID == nil)
        #expect(spend.amount == 5)
        #expect(goal.target == nil)
        #expect(goal.deadline == nil)
        #expect(debt.dueDate == nil)
        #expect(debt.note == "Bank")
        #expect(debt.amount == 100)
        #expect(asset.note.isEmpty)
        #expect(asset.amount == nil)
        #expect(cleared("spend", 0)?.clears == [.note, .category])
    }
    
    // MARK: - Settings
    
    @Test func aValueTheAppDoesNotHaveOpensItsScreen() {
        let asked: [(SettingKey, String, AssistantScreen)] = [
            (.language, "tlh", .language),
            (.mainCurrency, "XYZ", .currency),
            (.entryCurrency, "XYZ", .entryCurrency),
            (.theme, "purple", .appearance),
            (.haptics, "maybe", .settings)
        ]
        
        for (key, value, screen) in asked {
            let output = output(AssistantOp(kind: .edit, type: "settings", setting: key, value: value), in: snapshot())
            #expect(output.cards == [.link(LinkCard(screen: screen))], "\(key)")
        }
    }
    
    // MARK: - Helpers
    
    private func snapshot(payments: [Payment] = [], spends: [Spend] = []) -> AssistantSnapshot {
        .reading(today: today, categories: [transport, fun], payments: payments, spends: spends)
    }
    
    private func spend(_ note: String, _ amount: Decimal, day: Int, categoryID: UUID? = nil) -> Spend {
        let day = String(format: "2026-11-%02d", day)
        return Spend(amount: amount, currencyCode: "RUB", day: Fixture.day(day), categoryID: categoryID, note: note, createdAt: Fixture.moment(day, 9))
    }
    
    private func output(_ op: AssistantOp, maps numbers: ContextMaps? = nil, in snapshot: AssistantSnapshot) -> ToolOutput {
        EditTool().run(op, maps: numbers ?? maps, snapshot: snapshot)
    }
    
    private func bulk(_ op: AssistantOp, maps numbers: ContextMaps? = nil, in snapshot: AssistantSnapshot) -> ActionCard? {
        let cards = output(op, maps: numbers, in: snapshot).cards
        guard cards.count == 1, case .action(let card) = cards[0] else { return nil }
        return card
    }
    
    private func change(_ op: AssistantOp, maps numbers: ContextMaps, in snapshot: AssistantSnapshot) -> ChangeCard? {
        guard case .change(let card)? = output(op, maps: numbers, in: snapshot).cards.first else { return nil }
        return card
    }
    
    private func deletion(_ op: AssistantOp, in snapshot: AssistantSnapshot) -> DeletionCard? {
        guard case .deletion(let card)? = DeleteTool().run(op, maps: maps, snapshot: snapshot).cards.first else { return nil }
        return card
    }
    
    private func targets(of output: ToolOutput) -> [TargetRef] {
        output.cards.compactMap { card in
            guard case .change(let change) = card else { return nil }
            return change.target
        }
    }
}
