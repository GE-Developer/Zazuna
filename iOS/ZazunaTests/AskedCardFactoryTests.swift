//
//  AskedCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct AskedCardFactoryTests {
    private var outlook: [CardFigure] {
        [
            CardFigure(key: .until, value: .day("2026-12-04")),
            CardFigure(key: .days, value: .count(6)),
            CardFigure(key: .balance, value: .money(rubles(50_000))),
            CardFigure(key: .payments, value: .money(rubles(30_000))),
            CardFigure(key: .incomes, value: .money(rubles(0))),
            CardFigure(key: .lowest, value: .money(rubles(20_000))),
            CardFigure(key: .lowestDay, value: .day("2026-12-01")),
            CardFigure(key: .usualLowest, value: .money(rubles(18_000))),
            CardFigure(key: .usualLowestDay, value: .day("2026-12-04")),
            CardFigure(key: .onDay, value: .money(rubles(20_000))),
            CardFigure(key: .perDay, value: .money(rubles(3_333)))
        ]
    }
    
    private let day = "2026-11-28"
    
    // MARK: - Outlook
    
    @Test func theOutlookStartsWithTheLowestBalance() throws {
        let usage = try Usage()
        let rent = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-10-01")
        let card = ShowCard(type: .outlook, day: day, figures: outlook + [CardFigure(key: .count, value: .count(1))], items: [.charge(payment: rent.id, day: "2026-12-01")])
        
        try usage.run {
            let values = usage.cardValues
            let section = try #require(item(for: card, in: usage).sections.first)
            
            #expect(section.title == L10n("Assistant.lowest"))
            #expect(section.total == values.strings(rubles(20_000)))
            #expect(section.notes == [values.text(.day("2026-12-01")), String(format: L10n("Assistant.usualPace"), values.strings(rubles(18_000)).full)])
            #expect(section.period?.title == values.text(.period(from: "2026-11-29", to: "2026-12-04")))
            #expect(section.figures.map(\.title) == [
                L10n("Spends.payments"),
                L10n("Income.expected"),
                String(format: L10n("Assistant.balanceOn"), values.text(.day("2026-12-04"))),
                L10n("Assistant.freePerDay")
            ])
            #expect(section.rows.map(\.name) == ["Аренда"])
        }
    }
    
    @Test(arguments: [OutlookFit.yes, .no, .onlyWithIncome])
    func theVerdictComesFirstWithoutAnAskedAmount(fit: OutlookFit) throws {
        let usage = try Usage()
        let card = ShowCard(type: .outlook, day: day, figures: outlook + [
            CardFigure(key: .lasts, value: .text(fit.rawValue)),
            CardFigure(key: .shortBy, value: .money(rubles(2_000)))
        ])
        
        try usage.run {
            let item = item(for: card, in: usage)
            let section = try #require(item.sections.first)
            let verdict = verdict(fit, shortBy: rubles(2_000), in: usage)
            
            #expect(section.verdict == verdict)
            #expect(section.title == L10n("Assistant.lowest"))
            #expect(section.notes.count == 2)
            #expect(item.summary.hasPrefix(verdict))
        }
    }
    
    @Test(arguments: [OutlookFit.yes, .no, .onlyWithIncome])
    func anAskedAmountGetsItsVerdict(fit: OutlookFit) throws {
        let usage = try Usage()
        let asked = MoneyValue(amount: 200, code: "EUR")
        let card = ShowCard(type: .outlook, query: ShowQuery(amount: asked), day: day, figures: outlook + [
            CardFigure(key: .asked, value: .money(asked)),
            CardFigure(key: .afterAsked, value: .money(rubles(-2_000))),
            CardFigure(key: .fit, value: .text(fit.rawValue)),
            CardFigure(key: .shortBy, value: .money(rubles(2_000)))
        ])
        
        try usage.run {
            let values = usage.cardValues
            let item = item(for: card, in: usage)
            let section = try #require(item.sections.first)
            
            #expect(section.verdict == verdict(fit, shortBy: rubles(2_000), in: usage))
            #expect(item.summary.hasPrefix(section.verdict ?? "-"))
            #expect(section.title == String(format: L10n("Assistant.lowestAfter"), values.strings(asked).full))
            #expect(section.total == values.strings(rubles(-2_000)))
            #expect(section.notes.isEmpty)
            #expect(section.figures.map(\.title) == [L10n("Spends.payments"), L10n("Income.expected"), L10n("Assistant.lowest")])
            #expect(section.figures.last?.amount == values.strings(rubles(18_000)))
        }
    }
    
    @Test func anAskedAmountWithoutARateHasNoVerdict() throws {
        let usage = try Usage()
        let asked = MoneyValue(amount: 500, code: "XYZ")
        let lasts = outlook + [CardFigure(key: .lasts, value: .text(OutlookFit.yes.rawValue))]
        let card = ShowCard(type: .outlook, query: ShowQuery(amount: asked), day: day, figures: lasts + [CardFigure(key: .asked, value: .money(asked))])
        
        try usage.run {
            let section = try #require(item(for: card, in: usage).sections.first)
            let plain = try #require(item(for: ShowCard(type: .outlook, day: day, figures: lasts), in: usage).sections.first)
            
            #expect(section.verdict == nil)
            #expect(section.title == L10n("Assistant.lowest"))
            #expect(section.figures.last?.text == L10n("Assets.noRate"))
            #expect(plain.verdict == L10n("Assistant.fits"))
        }
    }
    
    @Test func withoutABalanceTheOutlookShowsPaymentsAndOffersToTurnItOn() throws {
        let usage = try Usage()
        let figures = [
            CardFigure(key: .until, value: .day("2026-12-04")),
            CardFigure(key: .balanceState, value: .text("off")),
            CardFigure(key: .payments, value: .money(rubles(30_000))),
            CardFigure(key: .incomes, value: .money(rubles(0)))
        ]
        let off = item(for: ShowCard(type: .outlook, day: day, figures: figures, isBalanceOff: true), in: usage)
        let empty = item(for: ShowCard(type: .outlook, day: day, figures: figures), in: usage)
        usage.run { usage.balanceSettings.choose(true) }
        let on = item(for: ShowCard(type: .outlook, day: day, figures: figures, isBalanceOff: true), in: usage)
        
        #expect(off.emptyText == L10n("Assistant.balanceOff"))
        #expect(off.turnOn?.tap == .turnOnBalance)
        #expect(off.sections.map(\.title) == [CostMode.stillToPay.title])
        #expect(off.sections.first?.total == usage.cardValues.strings(rubles(30_000)))
        #expect(off.sections.first?.figures.map(\.title) == [L10n("Income.expected")])
        #expect(empty.sections.first?.figures.map(\.text) == [L10n("Balance.empty.spoken"), ""])
        #expect(on.turnOn == nil)
        #expect(on.refresh?.op.type == ShowType.outlook.rawValue)
        #expect(on.sections == off.sections)
    }
    
    @Test func aBalanceWithoutASumSaysWhy() throws {
        let usage = try Usage()
        let texts = [ShowOutlook.noRate, ShowOutlook.notComputed, "not set up"].map { state in
            item(for: ShowCard(type: .outlook, day: day, figures: [
                CardFigure(key: .until, value: .day("2026-12-04")),
                CardFigure(key: .balanceState, value: .text(state)),
                CardFigure(key: .payments, value: .money(rubles(0)))
            ]), in: usage).sections.first?.figures.first?.text
        }
        
        #expect(texts == [L10n("Assets.noRate"), L10n("Assistant.notCalculated"), L10n("Balance.empty.spoken")])
    }
    
    // MARK: - Rate
    
    @Test func aRateShowsTheConvertedAmountAndOneUnit() throws {
        let usage = try Usage()
        let card = { (asked: MoneyValue, converted: MoneyValue, rate: MoneyValue) in
            ShowCard(type: .rate, query: ShowQuery(amount: asked, toCurrency: converted.code), day: day, figures: [
                CardFigure(key: .asked, value: .money(asked)),
                CardFigure(key: .converted, value: .money(converted)),
                CardFigure(key: .rate, value: .money(rate)),
                CardFigure(key: .ratesDay, value: .day("2026-11-27"))
            ])
        }
        
        try usage.run {
            let values = usage.cardValues
            let euros = try #require(item(for: card(euro(50), rubles(5_000), rubles(100)), in: usage).sections.first)
            let back = try #require(item(for: card(rubles(1_000), euro(10), rubles(100)), in: usage).sections.first)
            let one = try #require(item(for: card(euro(1), rubles(100), rubles(100)), in: usage).sections.first)
            
            #expect(euros.title == values.strings(euro(50)).full)
            #expect(euros.total == values.strings(rubles(5_000)))
            #expect(euros.notes == [String(format: L10n("Assistant.asOf"), values.text(.day("2026-11-27")))])
            #expect([euros, back].map { $0.figures.map(\.title) } == [[values.strings(euro(1)).full], [values.strings(euro(1)).full]])
            #expect(euros.figures.first?.amount == values.strings(rubles(100)))
            #expect(one.figures.isEmpty)
            #expect(item(for: ShowCard(type: .rate, day: day), in: usage).emptyText == L10n("Assets.noRate"))
        }
    }
    
    // MARK: - Periods
    
    @Test func aPeriodWithNothingInItIsStillAnswered() throws {
        let usage = try Usage()
        let month = ShowQuery(from: "2026-11-01", to: "2026-11-28")
        var lent = month
        lent.debtKind = .lent
        let zero = FactValue.money(rubles(0))
        let cards = [
            ShowCard(type: .goals, query: month, day: day, figures: [CardFigure(key: .putAside, value: zero)]),
            ShowCard(type: .debts, query: month, day: day, figures: [CardFigure(key: .paidBack, value: zero)]),
            ShowCard(type: .debts, query: lent, day: day, figures: [CardFigure(key: .paidBack, value: zero)])
        ]
        
        usage.run {
            let sections = cards.compactMap { item(for: $0, in: usage).sections.first }
            
            #expect(sections.map(\.title) == [L10n("Goals.split"), L10n("Debts.repaid.column"), L10n("Assistant.repaidToMe")])
            #expect(sections.allSatisfy { $0.total == usage.cardValues.strings(rubles(0)) && $0.rows.isEmpty })
            #expect(Set(sections.compactMap(\.period?.title)).count == 1)
        }
    }
    
    @Test func upcomingNamesItsDays() throws {
        let usage = try Usage()
        let rent = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-10-01")
        let title = { (query: ShowQuery) in
            item(for: ShowCard(type: .upcoming, query: query, day: day, items: [.charge(payment: rent.id, day: "2026-12-01")]), in: usage).sections.first?.period?.title
        }
        let period = { (from: String, to: String) in usage.cardValues.text(.period(from: from, to: to)) }
        
        #expect(title(ShowQuery(days: 7)) == period("2026-11-28", "2026-12-04"))
        #expect(title(ShowQuery(from: "2026-12-01", to: "2026-12-31")) == period("2026-12-01", "2026-12-31"))
    }
    
    // MARK: - Pace
    
    @Test func theAskedAmountAndDateAreLinesOfTheRecord() throws {
        let usage = try Usage.premium()
        let goal = try usage.goal("Отпуск", target: 60_000)
        let card = ShowCard(type: .goals, target: .goal(goal.id), day: day, figures: [
            CardFigure(key: .askedPerMonth, value: .money(rubles(5_000))),
            CardFigure(key: .monthsNeeded, value: .count(12)),
            CardFigure(key: .reachedIn, value: .month("2027-11")),
            CardFigure(key: .askedDay, value: .day("2027-06-30")),
            CardFigure(key: .needByAsked, value: .money(rubles(8_571)))
        ])
        
        try usage.run {
            let values = usage.cardValues
            let figures = try #require(item(for: card, in: usage).sections.first).figures
            
            #expect(figures.map(\.title) == ["\(values.strings(rubles(5_000)).full) \(L10n("Ledger.trend.monthly"))", values.text(.day("2027-06-30"))])
            #expect(figures.map(\.text) == [values.text(.month("2027-11")), String(format: L10n("Goals.need"), values.strings(rubles(8_571)).full)])
        }
    }
    
    // MARK: - Helpers
    
    private func item(for card: ShowCard, in usage: Usage) -> ShowCardItem {
        usage.showCards().item(for: card, id: UUID())
    }
    
    private func verdict(_ fit: OutlookFit, shortBy: MoneyValue, in usage: Usage) -> String {
        switch fit {
        case .yes: L10n("Assistant.fits")
        case .no: String(format: L10n("Assistant.shortBy"), usage.cardValues.strings(shortBy).full)
        case .onlyWithIncome: L10n("Assistant.onlyWithIncome")
        }
    }
    
    private func rubles(_ amount: Decimal) -> MoneyValue {
        MoneyValue(amount: amount, code: "RUB")
    }
    
    private func euro(_ amount: Decimal) -> MoneyValue {
        MoneyValue(amount: amount, code: "EUR")
    }
}
