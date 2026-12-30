//
//  DraftsCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DraftsCardFactoryTests {
    // MARK: - Statuses
    
    @Test func aWrittenDraftOpensItsRecordAndADeletedOneIsGone() throws {
        let usage = try Usage()
        let taxi = try usage.spend(500, on: "2026-11-27", note: "Такси")
        let coffee = try usage.spend(350, on: "2026-11-27", note: "Кофе")
        let drafts = [
            DraftPayload(id: taxi.id, type: .spend, done: true),
            DraftPayload(id: coffee.id, type: .spend, title: "Кофе", amount: 350, currency: "RUB", day: "2026-11-27", marks: [.amount]),
            DraftPayload(id: UUID(), type: .spend, done: true),
            DraftPayload(id: UUID(), type: .repayment, amount: 100, currency: "RUB", day: "2026-11-27", debtID: UUID())
        ]
        
        usage.run {
            let rows = item(for: drafts, in: usage).rows
            let added = CardStatusItem(text: L10n("Assistant.added"), isDone: true)
            let gone = CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
            
            #expect(rows.map(\.status) == [added, added, gone, gone])
            #expect(rows.map { $0.record?.openedRef } == [.spend(taxi.id), .spend(coffee.id), nil, nil])
            #expect(rows.allSatisfy { $0.button == nil && $0.marks.isEmpty })
        }
    }
    
    @Test func aDraftWithoutAGoalAsksForAnActiveOne() throws {
        let usage = try Usage.premium()
        let trip = try usage.goal("Отпуск", minutesAgo: 2)
        _ = try usage.goal("Машина", completed: "2026-10-01", minutesAgo: 1)
        var deposit = DraftPayload(id: UUID(), type: .goalDeposit, amount: 1_000, currency: "RUB", day: "2026-11-27", marks: [.goal], needsGoal: true)
        
        let asking = item(for: [deposit], in: usage)
        deposit.goalID = trip.id
        deposit.marks = []
        deposit.needsGoal = false
        let chosen = item(for: [deposit], in: usage)
        
        #expect(asking.goals.map(\.id) == [trip.id])
        #expect(asking.rows.map(\.isGoalNeeded) == [true])
        #expect(asking.rows[0].button == nil && asking.rows[0].marks.isEmpty)
        #expect(chosen.goals.isEmpty)
        #expect(chosen.rows.map(\.isGoalNeeded) == [false])
        #expect(chosen.rows.map { $0.button?.tap } == [.row(0)])
        #expect(chosen.rows.map(\.title) == ["Отпуск"])
    }
    
    @Test func aCategoryThatExistsIsADuplicateAndNotADoneRow() throws {
        let usage = try Usage()
        
        try usage.run {
            let known = try #require(usage.categories.categories.first { $0.kind == .spending })
            let drafts = [known.title, "Рыбалка"].map { DraftPayload(id: UUID(), type: .category, title: $0, code: CategoryKind.spending.rawValue) }
            let rows = item(for: drafts, in: usage).rows
            
            #expect(rows.map(\.status) == [CardStatusItem(text: L10n("Assistant.duplicate"), isDone: false), nil])
            #expect(rows.map { $0.button?.tap } == [nil, .row(1)])
        }
    }
    
    // MARK: - Buttons
    
    @Test func onlyACheckedExpenseAndACategoryAreAddedWithoutAForm() throws {
        let usage = try Usage()
        let drafts = [
            spend("Такси"),
            spend("Кофе", marks: [.amount]),
            spend("Обед", duplicate: "Обед"),
            spend("Билет", marks: [.goal]),
            DraftPayload(id: UUID(), type: .category, title: "Рыбалка", code: CategoryKind.spending.rawValue),
            DraftPayload(id: UUID(), type: .income, title: "Подарок", amount: 500, currency: "RUB", day: "2026-11-27")
        ]
        
        usage.run {
            let card = item(for: drafts, in: usage)
            let add = L10n("Assistant.add")
            let review = L10n("Assistant.review")
            
            #expect(card.rows.map { $0.button?.title } == [add, review, review, review, add, review])
            #expect(card.rows.map(\.marks) == [[], [L10n("AI.check.amount")], [L10n("Assistant.duplicate")], [L10n("Assistant.check")], [], []])
            #expect(card.button == nil)
        }
    }
    
    @Test func aDebtAndItsRepaymentSayWhoOwes() throws {
        let usage = try Usage()
        let anna = try usage.debt("Анна", 300, kind: .lent)
        let day = "2026-11-27"
        let drafts = [
            DraftPayload(id: UUID(), type: .debt, title: "Банк", amount: 100, currency: "RUB", code: "loan", direction: .borrowed),
            DraftPayload(id: UUID(), type: .debt, title: "Иван", amount: 100, currency: "RUB", code: "personal", direction: .lent, marks: [.debtKind]),
            DraftPayload(id: UUID(), type: .debt, amount: 100, currency: "RUB", direction: .lent, marks: [.note]),
            DraftPayload(id: UUID(), type: .repayment, amount: 100, currency: "RUB", day: day, debtID: anna.id, marks: [.debt])
        ]
        
        usage.run {
            let rows = item(for: drafts, in: usage).rows
            let lent = DebtKind.lent.title
            
            #expect(rows.map(\.title) == ["Банк", "Иван", lent, "Анна"])
            #expect(rows.map(\.details) == [
                [DebtKind.borrowed.title, DebtCategory.loan.title],
                [lent, DebtCategory.personal.title],
                [],
                [L10n("Debts.payment"), lent]
            ])
            #expect(rows.map(\.marks) == [[], [L10n("AI.check.debtKind")], [L10n("AI.check.name")], [L10n("AI.check.debt")]])
        }
    }
    
    @Test func addAllCountsTheCheckedExpensesStillWaiting() throws {
        let usage = try Usage()
        let taxi = try usage.spend(500, on: "2026-11-27", note: "Такси")
        let drafts = [spend("Кофе"), spend("Обед"), spend("Билет", marks: [.amount]), DraftPayload(id: taxi.id, type: .spend, done: true)]
        
        usage.run {
            #expect(item(for: drafts, in: usage).button == CardButtonItem(title: String(format: L10n("Assistant.addAll"), 2), tap: .all, isProminent: true))
            #expect(item(for: Array(drafts.dropFirst()), in: usage).button == nil)
            #expect(item(for: drafts, in: usage).rows.map { $0.button?.isProminent } == [false, false, false, nil])
            #expect(item(for: [drafts[0], drafts[3]], in: usage).rows.map { $0.button?.isProminent } == [true, nil])
        }
    }
    
    // MARK: - Icons
    
    @Test func aDraftCarriesItsCategory() throws {
        let usage = try Usage()
        let trips = try usage.categories.add(name: "Поездки", kind: .spending)
        var taxi = spend("Такси")
        taxi.categoryID = trips
        var lost = spend("Кофе")
        lost.categoryID = UUID()
        
        usage.run {
            let rows = item(for: [taxi, lost, spend("Обед")], in: usage).rows
            
            #expect(rows.map { $0.category?.id } == [trips, nil, nil])
            #expect(rows.map(\.type) == [.spend, .spend, .spend])
        }
    }
    
    // MARK: - Helpers
    
    private func spend(_ title: String, marks: [AIField] = [], duplicate: String? = nil) -> DraftPayload {
        DraftPayload(id: UUID(), type: .spend, title: title, amount: 500, currency: "RUB", day: "2026-11-27", marks: marks, duplicate: duplicate)
    }
    
    private func item(for drafts: [DraftPayload], in usage: Usage) -> DraftsCardItem {
        usage.run {
            DraftsCardFactory(writer: usage.cardWriter(), now: Usage.now, rows: usage.cardRows(), values: usage.cardValues)
                .item(for: DraftsCard(drafts: drafts), id: UUID())
        }
    }
}
