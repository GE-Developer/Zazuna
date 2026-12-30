//
//  ActionCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ActionCardFactoryTests {
    // MARK: - Marking a payment paid
    
    @Test func aSumInAnotherCurrencyIsNotPromisedForAPayment() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let ref = TargetRef.charge(payment: netflix.id, day: "2026-11-05")
        let cards = [nil, "RUB", "USD"].map { ActionCard(action: .markPaid, rows: [WriteTarget(ref: ref)], amount: 950, currencyCode: $0) }
        
        usage.run {
            let asked = usage.cardValues.text(.money(MoneyValue(amount: 950, code: "RUB")))
            let rows = cards.compactMap { list(of: $0, in: usage).rows.first }
            
            #expect(rows.map(\.effect) == [asked, asked, nil])
            #expect(rows.allSatisfy { $0.button?.tap == .row(0) && $0.change == nil })
        }
    }
    
    @Test func aPaidDayOnlyWaitsForAnotherSumAndShowsBoth() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        try usage.payments.setPaidAmount(950, on: Fixture.day("2026-11-05"), of: netflix.id)
        let old = FactValue.money(MoneyValue(amount: 950, code: "RUB"))
        let targets = ["2026-11-05", "2026-11-06"].map { WriteTarget(ref: .charge(payment: netflix.id, day: $0), effect: old) }
        
        usage.run {
            let plain = list(of: ActionCard(action: .markPaid, rows: targets), in: usage).rows
            let other = list(of: ActionCard(action: .markPaid, rows: [targets[0]], amount: 700), in: usage).rows
            let texts = [950, 700].map { usage.cardValues.text(.money(MoneyValue(amount: $0, code: "RUB"))) }
            
            #expect(plain.map { $0.button?.tap } == [nil, nil])
            #expect(plain.map { $0.record?.openedRef } == [targets[0].ref, nil])
            #expect(plain.map(\.status) == [CardStatusItem(text: L10n("Assistant.already.paid"), isDone: false), CardStatusItem(text: L10n("Assistant.gone"), isDone: false)])
            #expect(other.map(\.change) == [ChangeLineItem(id: 0, title: CommonTitles().amount, before: texts[0], after: texts[1])])
            #expect(other.map(\.effect) == [nil])
            #expect(other.map { $0.button?.tap } == [.row(0)])
        }
    }
    
    // MARK: - Already done
    
    @Test func theCardsOwnActionIsDoneAndAnEarlierOneIsOnlyMentioned() throws {
        let usage = try Usage()
        var netflix = Fixture.payment(first: "2026-10-05")
        netflix.isArchived = true
        try usage.payments.save(netflix)
        let targets = [WriteTarget(ref: .payment(netflix.id), done: true), WriteTarget(ref: .payment(netflix.id)), WriteTarget(ref: .payment(UUID()))]
        
        usage.run {
            let rows = list(of: ActionCard(action: .pause, rows: targets), in: usage).rows
            
            #expect(rows.map(\.status) == [
                CardStatusItem(text: L10n("Assistant.done.paused"), isDone: true),
                CardStatusItem(text: L10n("Assistant.already.paused"), isDone: false),
                CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
            ])
            #expect(rows.map { $0.record?.openedRef } == [.payment(netflix.id), .payment(netflix.id), nil])
            #expect(rows.allSatisfy { $0.button == nil })
        }
    }
    
    @Test func aClosedPaydayTellsWhetherItWasReceivedOrSkipped() throws {
        let usage = try Usage()
        let salary = Fixture.plan()
        let bonus = Fixture.plan("Премия", skipped: ["2026-11-05"])
        try usage.plans.save(salary)
        try usage.plans.save(bonus)
        let receipt = try usage.receive(salary, planned: "2026-11-05")
        let targets = [salary, bonus].map { WriteTarget(ref: .expected(plan: $0.id, day: "2026-11-05")) }
        
        usage.run {
            let received = CardStatusItem(text: L10n("Assistant.already.received"), isDone: false)
            let skipped = CardStatusItem(text: L10n("Assistant.already.skipped"), isDone: false)
            
            for action in [ActKind.receive, .skip] {
                let rows = list(of: ActionCard(action: action, rows: targets), in: usage).rows
                
                #expect(rows.map(\.status) == [received, skipped])
                #expect(rows.map { $0.record?.openedRef } == [.income(receipt.id), targets[1].ref])
            }
        }
    }
    
    // MARK: - Repeating and adjusting
    
    @Test func aRepeatedSpendShowsAndEditsTheCopy() throws {
        let usage = try Usage()
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let copyID = UUID()
        let card = ActionCard(action: .repeatToday, rows: [WriteTarget(ref: .spend(lunch.id), createID: copyID)])
        
        let before = try #require(list(of: card, in: usage).rows.first)
        #expect(before.record?.openedRef == .spend(lunch.id))
        #expect(before.button?.tap == .row(0))
        #expect(before.editedRef == nil)
        
        var copy = lunch
        copy.id = copyID
        copy.day = Usage.today
        try usage.spends.save(copy)
        
        let after = try #require(list(of: card, in: usage).rows.first)
        #expect(after.record?.openedRef == .spend(copyID))
        #expect(after.editedRef == .spend(copyID))
        #expect(after.button == nil)
        #expect(after.status?.isDone == true)
    }
    
    @Test func aCorrectionShowsTheCurrentSumAndThenItsRecord() async throws {
        let usage = try Usage()
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        _ = try usage.spend(1_000, on: "2026-11-05")
        await usage.balanceService.refresh(today: Usage.now)
        let id = UUID()
        let card = ActionCard(action: .adjustBalance, rows: [WriteTarget(ref: .balanceRecord(id), createID: id)], amount: 45_000)
        
        try usage.run {
            let current = usage.cardValues.text(.money(MoneyValue(amount: 49_000, code: "RUB")))
            let asked = usage.cardValues.text(.money(MoneyValue(amount: 45_000, code: "RUB")))
            let row = try #require(list(of: card, in: usage).rows.first)
            
            #expect(row.record?.content == .value(title: L10n("Balance.title"), value: current))
            #expect(row.record?.openedRef == nil)
            #expect(row.effect == String(format: L10n("Assistant.adjustTo"), asked))
            #expect(row.button?.tap == .row(0))
        }
        
        try usage.balance.save(BalanceRecord(id: id, amount: 45_000, currencyCode: "RUB", now: Usage.now, calendar: Fixture.calendar))
        let saved = try #require(list(of: card, in: usage).rows.first)
        
        #expect(saved.record?.openedRef == .balanceRecord(id))
        #expect(saved.status?.isDone == true)
        #expect(saved.effect == nil && saved.button == nil)
    }
    
    // MARK: - Several rows
    
    @Test func oneButtonForAllRemainsOnlyWhileSeveralRowsWait() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05", minutesAgo: 2)
        let spotify = try usage.payment("Spotify", 199, first: "2026-10-06", minutesAgo: 1)
        let card = ActionCard(action: .pause, rows: [netflix, spotify].map { WriteTarget(ref: .payment($0.id)) }, isBulk: true)
        
        let both = list(of: card, in: usage)
        var paused = netflix
        paused.isArchived = true
        try usage.payments.save(paused)
        let single = list(of: card, in: usage)
        
        #expect(both.button?.tap == .all)
        #expect(both.button?.label.hasSuffix(", Netflix, Spotify") == true)
        #expect(both.rows.allSatisfy { $0.button == nil })
        #expect(both.button?.isProminent == true)
        #expect(both.title == nil)
        #expect(single.button == nil)
        #expect(single.rows.map { $0.button?.tap } == [nil, .row(1)])
        #expect(single.rows[1].button?.isProminent == true)
        #expect(single.title == nil)
    }
    
    @Test func onlyAnOpenChoiceAsksWhichOne() throws {
        let usage = try Usage()
        let payments = try ["Netflix", "Spotify"].map { try usage.payment($0, 799, first: "2026-10-05") }
        let rows = payments.map { WriteTarget(ref: .charge(payment: $0.id, day: "2026-11-05")) }
        
        usage.run {
            let choice = list(of: ActionCard(action: .markPaid, rows: rows), in: usage)
            let every = list(of: ActionCard(action: .markPaid, rows: rows, isEvery: true), in: usage)
            
            #expect(choice.title == L10n("Assistant.which"))
            #expect(every.title == nil)
            #expect(every.rows.map { $0.button?.tap } == [.row(0), .row(1)])
            #expect(every.rows.allSatisfy { $0.button?.isProminent == false })
        }
    }
    
    @Test func aRecordOverTheFreeLimitIsShownLockedWithoutAButton() throws {
        let usage = try Usage.premium()
        _ = try usage.goal("Отпуск", target: 60_000, minutesAgo: 1)
        let car = try usage.goal("Машина", target: 900_000)
        usage.purchases.testTier = .free
        
        usage.run {
            let row = list(of: ActionCard(action: .complete, rows: [WriteTarget(ref: .goal(car.id))]), in: usage).rows.first
            
            #expect(row?.record?.isLocked == true)
            #expect(row?.button == nil)
            #expect(row?.status == nil)
        }
    }
    
    @Test func anEmptyCardSaysWhatWasLookedForAndOffersAllTime() throws {
        let usage = try Usage()
        let query = SearchQuery(intent: .find, kinds: [.spending], words: ["пицца"], from: "2026-11-22", to: "2026-11-22")
        
        usage.run {
            let periods = CardPeriodFormatter(locale: usage.cardValues.locale, calendar: Fixture.calendar, now: Usage.now)
            let day = periods.text(from: Fixture.day("2026-11-22"), to: Fixture.day("2026-11-22"))
            let dated = item(for: ActionCard(action: .change, query: query), in: usage)
            let plain = list(of: ActionCard(action: .repeatToday), in: usage)
            
            #expect(dated.list.emptyText == String(format: L10n("Assistant.empty.day"), "пицца", day))
            #expect(dated.summary == dated.list.emptyText)
            #expect(dated.list.search?.op.span == .all)
            #expect(dated.list.search?.op.words == ["пицца"])
            #expect(plain.emptyText == CommonTitles().noResults)
            #expect(plain.search == nil)
        }
    }
    
    // MARK: - One change for several records
    
    @Test func theButtonCountsTheTickedRowsAndSaysWhatChanges() throws {
        let usage = try Usage()
        let trips = try usage.categories.add(name: "Поездки", kind: .spending)
        let spends = try (0..<3).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)", note: "Такси") }
        var moved = spends[2]
        moved.categoryID = trips
        try usage.spends.save(moved)
        let refs = spends.map { TargetRef.spend($0.id) } + [.spend(UUID())]
        let proposal = DraftPayload(id: UUID(), type: .spend, categoryID: trips)
        let card = ActionCard(action: .change, rows: refs.map { WriteTarget(ref: $0) }, isBulk: true, proposal: proposal, excluded: [1])
        
        usage.run {
            let item = item(for: card, in: usage)
            let title = String(format: L10n("Assistant.changeCount"), 1)
            let change = "\(CommonTitles().category) Поездки"
            
            #expect(item.list.rows.map(\.isTicked) == [true, false, nil, nil])
            #expect(item.list.rows.map { $0.record?.openedRef } == [nil, nil, refs[2], nil])
            #expect(item.list.rows.map(\.status) == [
                nil,
                nil,
                CardStatusItem(text: L10n("Assistant.already.set"), isDone: false),
                CardStatusItem(text: L10n("Assistant.gone"), isDone: false)
            ])
            #expect(item.list.rows.allSatisfy { $0.button == nil })
            #expect(item.list.button == CardButtonItem(title: title, label: "\(title), \(change)", tap: .all, isProminent: true))
            #expect(item.list.lines.map(\.text) == [change])
            #expect(item.list.title == nil)
            #expect(item.list.note == nil)
            #expect(item.summary == "\(title), \(change)")
        }
    }
    
    @Test func nothingTickedLeavesNothingToTap() throws {
        let usage = try Usage()
        let trips = try usage.categories.add(name: "Поездки", kind: .spending)
        let spends = try (0..<2).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)") }
        let proposal = DraftPayload(id: UUID(), type: .spend, categoryID: trips)
        let rows = spends.map { WriteTarget(ref: .spend($0.id)) }
        let untouched = ActionCard(action: .change, rows: rows, isBulk: true, proposal: proposal, excluded: [0, 1])
        let saved = ActionCard(action: .change, rows: [rows[0].markedDone, rows[1]], isBulk: true, proposal: proposal, excluded: [1])
        
        #expect(list(of: untouched, in: usage).button?.isEnabled == false)
        #expect(list(of: saved, in: usage).button == nil)
        #expect(list(of: saved, in: usage).rows.map(\.isTicked) == [nil, false])
        #expect(list(of: saved, in: usage).rows.map { $0.status?.isDone } == [true, nil])
    }
    
    @Test func aShortenedListSaysHowManyWereFound() throws {
        let usage = try Usage()
        let spend = try usage.spend(100, on: "2026-11-10")
        let rows = [WriteTarget(ref: .spend(spend.id))] + (0..<199).map { _ in WriteTarget(ref: .spend(UUID())) }
        let proposal = DraftPayload(id: UUID(), type: .spend, clears: [.category])
        let card = ActionCard(action: .change, rows: rows, isBulk: true, proposal: proposal, total: 230)
        
        usage.run {
            #expect(list(of: card, in: usage).note == String(format: L10n("Assistant.countOf"), 200, 230))
            #expect(list(of: card, in: usage).lines.map(\.after) == [L10n("Assistant.none")])
        }
    }
    
    @Test func aCategoryDeletedMeanwhileTakesTheButtonAway() async throws {
        let usage = try Usage()
        let trips = try usage.categories.add(name: "Поездки", kind: .spending)
        let spend = try usage.spend(100, on: "2026-11-10")
        let proposal = DraftPayload(id: UUID(), type: .spend, categoryID: trips)
        let card = ActionCard(action: .change, rows: [WriteTarget(ref: .spend(spend.id))], isBulk: true, proposal: proposal)
        let category = try #require(usage.categories.category(id: trips))
        
        #expect(list(of: card, in: usage).button != nil)
        
        try await usage.categories.delete(category)
        let list = list(of: card, in: usage)
        
        #expect(list.button == nil)
        #expect(list.rows.map(\.isTicked) == [nil])
        #expect(list.lines.map(\.after) == [L10n("Assistant.gone")])
    }
    
    // MARK: - Helpers
    
    private func list(of card: ActionCard, in usage: Usage) -> WriteListItem {
        item(for: card, in: usage).list
    }
    
    private func item(for card: ActionCard, in usage: Usage) -> ActionCardItem {
        usage.run {
            let values = usage.cardValues
            let factory = ActionCardFactory(
                action: card.action,
                writer: usage.cardWriter(),
                rows: usage.cardRows(),
                values: values,
                lines: ChangeLineFactory(values: values),
                ops: { CardOpFactory(calendar: Fixture.calendar, now: Usage.now) }
            )
            return factory.item(for: card, id: UUID())
        }
    }
}
