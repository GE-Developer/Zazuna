//
//  ShowCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ShowCardFactoryTests {
    private let day = "2026-11-28"
    
    // MARK: - Lists
    
    @Test func aListShowsItsTotalAndRows() throws {
        let usage = try Usage()
        let netflix = try payment("Netflix", 799, kind: .subscription, in: usage)
        let rent = try payment("Аренда", 40_000, kind: .expense, in: usage)
        let figures = [CardFigure(key: .total, value: rubles(40_799)), CardFigure(key: .count, value: .count(2)), CardFigure(key: .noRate, value: .count(1))]
        let card = ShowCard(type: .payments, day: day, figures: figures, items: [.payment(netflix.id), .payment(rent.id)])
        var short = card
        short.items = [.payment(netflix.id)]
        
        try usage.run {
            let item = item(for: card, in: usage)
            let section = try #require(item.sections.first)
            let total = MoneyFormatter(locale: usage.cardValues.locale).strings(40_799, code: "RUB")
            
            #expect(item.sections.count == 1)
            #expect(item.shownCount == 5)
            #expect(section.title == CostMode.timeAdjusted.title(for: .month))
            #expect(section.total == total)
            #expect(section.rows.map(\.name) == ["Netflix", "Аренда"])
            #expect(section.notes == [CostSummary.excludedText(count: 1)].compactMap(\.self))
            #expect(section.moreTitle == String(format: L10n("Assistant.showAll"), 2))
            #expect(self.item(for: short, in: usage).sections.first?.moreTitle == L10n("Assistant.showMore"))
            #expect(item.refresh == nil)
        }
    }
    
    @Test func aLongListEndsWithItsOwnScreen() throws {
        let usage = try Usage.premium()
        let goals = try (0..<4).map { try usage.goal("Цель \($0)", target: 1_000) }
        let count = [CardFigure(key: .count, value: .count(64))]
        let long = ShowCard(type: .goals, day: day, figures: count, items: goals.map { .goal($0.id) })
        var whole = long
        whole.figures = [CardFigure(key: .count, value: .count(4))]
        
        let item = item(for: long, in: usage)
        let section = try #require(item.sections.first)
        let short = try #require(self.item(for: whole, in: usage).sections.first)
        
        #expect(item.shownCount == 3)
        #expect(section.moreTitle == L10n("Assistant.showMore"))
        #expect(section.screen == LinkCard(screen: .goals))
        #expect(section.screenTitle == String(format: L10n("Assistant.showAll"), 64))
        #expect(short.moreTitle == String(format: L10n("Assistant.showAll"), 4))
        #expect(short.screen == nil)
    }
    
    @Test func aCutListWithoutAScreenSaysHowMuchOfItIsShown() throws {
        let usage = try Usage.premium()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let card = { (type: ShowType, kinds: [CategoryKind], count: Int) in
            ShowCard(type: type, query: ShowQuery(kinds: kinds), day: day, figures: [CardFigure(key: .count, value: .count(count))], items: [.payment(netflix.id)])
        }
        let section = { (card: ShowCard) in item(for: card, in: usage).sections.first }
        
        #expect(section(card(.payments, [], 43))?.leftNote == String(format: L10n("Assistant.countOf"), 1, 43))
        #expect(section(card(.upcoming, [], 12))?.leftNote == String(format: L10n("Assistant.countOf"), 1, 12))
        #expect(section(card(.payments, [], 1))?.leftNote == nil)
        #expect(section(card(.payments, [.subscription], 43))?.leftNote == nil)
        #expect(section(card(.payments, [.subscription], 43))?.screen == LinkCard(screen: .subscriptions))
    }
    
    @Test func aDebtCardKeepsTheTotalOfItsOwnDay() throws {
        let usage = try Usage.premium()
        let anna = try usage.debt("Анна", 300, kind: .lent)
        let card = ShowCard(type: .debts, query: ShowQuery(debtKind: .lent), day: day, figures: [
            CardFigure(key: .left, value: rubles(500)),
            CardFigure(key: .count, value: .count(1)),
            CardFigure(key: .noRate, value: .count(1))
        ], items: [.debt(anna.id)])
        
        let sections = item(for: card, in: usage).sections
        
        #expect(sections.map(\.title) == [DebtKind.lent.title])
        #expect(sections.map(\.total) == [money(500)])
        #expect(sections.map(\.notes) == [[CostSummary.excludedText(count: 1)].compactMap(\.self)])
        #expect(sections.map { $0.rows.map(\.name) } == [["Анна"]])
        #expect(sections.map(\.screen) == [nil])
    }
    
    @Test func aLongListOfOneSideEndsWithItsOwnScreen() throws {
        let usage = try Usage.premium()
        let debts = try DebtKind.allCases.map { kind in try (0..<2).map { try usage.debt("Долг \($0)", 300, kind: kind) } }
        let sections = zip(DebtKind.allCases, debts).compactMap { kind, debts in
            item(for: ShowCard(type: .debts, query: ShowQuery(debtKind: kind), day: day, figures: [CardFigure(key: .count, value: .count(2))], items: [.debt(debts[0].id)]), in: usage).sections.first
        }
        
        #expect(sections.map(\.title) == DebtKind.allCases.map(\.title))
        #expect(sections.map(\.screen) == [LinkCard(screen: .debts), LinkCard(screen: .lent)])
        #expect(sections.flatMap(\.rows).allSatisfy { row in
            guard case .debt(let item) = row.content else { return false }
            return item.subtitle == L10n("Debts.due.none")
        })
    }
    
    @Test func anEmptyListNamesWhatIsMissing() throws {
        let usage = try Usage()
        let count = [CardFigure(key: .count, value: .count(0))]
        var bills = ShowCard(type: .payments, day: day, figures: count)
        bills.query.kinds = [.expense]
        
        usage.run {
            #expect(item(for: ShowCard(type: .goals, day: day, figures: count), in: usage).emptyText == L10n("Goals.Empty.title"))
            #expect(item(for: ShowCard(type: .payments, day: day, figures: count), in: usage).emptyText == PaymentKind.allCases.map(\.emptyTitle).joined(separator: "\n"))
            #expect(item(for: bills, in: usage).emptyText == PaymentKind.expense.emptyTitle)
            #expect([nil, DebtKind.borrowed, .lent].map { kind in
                item(for: ShowCard(type: .debts, query: ShowQuery(debtKind: kind), day: day, figures: count), in: usage).emptyText
            } == [L10n("Debts.Empty.title"), DebtKind.borrowed.emptyTitle, DebtKind.lent.emptyTitle])
            #expect(item(for: ShowCard(type: .imports, day: day), in: usage).emptyText == L10n("Assistant.importsElsewhere"))
            #expect(item(for: ShowCard(type: .goals, day: day), in: usage).emptyText == CommonTitles().noResults)
        }
    }
    
    // MARK: - One record
    
    @Test func aRecordShowsItsFiguresInsteadOfATotal() throws {
        let usage = try Usage()
        let phone = try usage.payment("Телефон", 5_000, kind: .expense, first: "2026-10-05", last: "2027-02-05")
        let figures = [
            CardFigure(key: .cost, value: rubles(5_000)),
            CardFigure(key: .chargesLeft, value: .count(3)),
            CardFigure(key: .sumLeft, value: rubles(15_000)),
            CardFigure(key: .status, value: .text("active"))
        ]
        let card = ShowCard(type: .payments, target: .payment(phone.id), day: day, figures: figures, items: [.charge(payment: phone.id, day: "2026-11-05")])
        
        try usage.run {
            let item = item(for: card, in: usage)
            let section = try #require(item.sections.first)
            let left = usage.cardValues.strings(MoneyValue(amount: 15_000, code: "RUB"))
            
            #expect(item.target?.openedRef == .payment(phone.id))
            #expect(section.title == nil)
            #expect(section.total == nil)
            #expect(section.figures.map(\.title) == [CostMode.timeAdjusted.title(for: .month), L10n("\(3) PaymentDetail.remaining")])
            #expect(section.figures.last?.amount == left)
            #expect(section.rows.count == 1)
        }
    }
    
    @Test func aDeletedRecordLeavesOnlyItsMark() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let card = ShowCard(type: .payments, target: .payment(netflix.id), day: "2026-11-20", figures: [CardFigure(key: .cost, value: rubles(799))])
        
        #expect(item(for: card, in: usage).refresh != nil)
        
        try usage.payments.delete(netflix)
        let gone = item(for: card, in: usage)
        
        #expect(gone.target?.isDeleted == true)
        #expect(gone.summary == L10n("Assistant.deleted"))
        #expect(gone.sections.isEmpty)
        #expect(gone.refresh == nil)
    }
    
    @Test func aLockedRecordIsNotCalledDeleted() throws {
        let usage = try Usage()
        _ = try usage.goal("Отпуск", target: 60_000, minutesAgo: 1)
        let car = try usage.goal("Машина", target: 900_000)
        let card = ShowCard(type: .goals, target: .goal(car.id), day: "2026-11-20", figures: [CardFigure(key: .saved, value: rubles(5_000))])
        
        let locked = item(for: card, in: usage)
        usage.purchases.testTier = .premium
        let open = item(for: card, in: usage)
        
        #expect(locked.target?.isLocked == true)
        #expect(locked.target?.isDeleted == false)
        #expect(locked.summary == LockedKind.goals.rowTitle)
        #expect(locked.sections.isEmpty)
        #expect(locked.refresh == nil)
        #expect(open.target?.isLocked == false)
        #expect(open.target?.name == "Машина")
    }
    
    // MARK: - Assets, net worth and signals
    
    @Test func anAssetHeadsItsJournalWithTheNetOfThePeriod() throws {
        let usage = try Usage()
        let flat = try usage.asset("Квартира", 100_000)
        let figures = [
            CardFigure(key: .value, value: rubles(100_000)),
            CardFigure(key: .share, value: .percent(40)),
            CardFigure(key: .income, value: rubles(9_000)),
            CardFigure(key: .expense, value: rubles(2_000)),
            CardFigure(key: .net, value: rubles(7_000)),
            CardFigure(key: .yield, value: .percent(7))
        ]
        let year = ShowCard(type: .assets, target: .asset(flat.id), day: day, figures: figures)
        var month = year
        month.query = ShowQuery(from: "2026-10-01", to: "2026-10-31")
        let trend = String(format: L10n("Ledger.trend.yield"), PercentFormatter(locale: usage.cardValues.locale).percent(0.07))
        
        let whole = try #require(item(for: year, in: usage).sections.first)
        let asked = try #require(item(for: month, in: usage).sections.first)
        
        #expect(whole.title == L10n("Ledger.trend.lead"))
        #expect(whole.total == MoneyFormatter(locale: usage.cardValues.locale).signedStrings(7_000, code: "RUB"))
        #expect(whole.notes == [trend])
        #expect(whole.figures.map(\.title) == [L10n("Assistant.assetShare"), L10n("Ledger.tile.income"), L10n("Ledger.tile.expense")])
        #expect(asked.title != whole.title)
        #expect(asked.notes.isEmpty)
        #expect(asked.figures.last?.title == L10n("Ledger.trend.lead"))
        #expect(asked.figures.last?.text == trend)
    }
    
    @Test func theNetWorthIsBuiltFromItsParts() throws {
        let usage = try Usage()
        let figures = [
            CardFigure(key: .netWorth, value: rubles(990)),
            CardFigure(key: .assets, value: rubles(1_000)),
            CardFigure(key: .balance, value: rubles(50)),
            CardFigure(key: .debts, value: rubles(60)),
            CardFigure(key: .cash, value: rubles(15)),
            CardFigure(key: .noValue, value: .count(2)),
            CardFigure(key: .noRate, value: .count(1))
        ]
        let values = usage.cardValues
        let strings = { (amount: Decimal) in values.strings(MoneyValue(amount: amount, code: "RUB")) }
        
        let item = item(for: ShowCard(type: .worth, day: day, figures: figures), in: usage)
        let section = try #require(item.sections.first)
        
        #expect(section.title == L10n("Assistant.netWorth"))
        #expect(section.total == strings(990))
        #expect(section.figures.map(\.title) == [L10n("Tab.assets"), L10n("Balance.title"), DebtKind.borrowed.title])
        #expect(section.figures.map(\.amount) == [strings(1_000), strings(50), strings(-60)])
        #expect(section.notes == [CostSummary.excludedText(count: 1)].compactMap(\.self))
        #expect(item.sections.count == 1)
        #expect(self.item(for: ShowCard(type: .worth, day: day), in: usage).emptyText == L10n("Assets.Empty.title"))
    }
    
    @Test func moneyLentStandsBesideTheNetWorth() throws {
        let usage = try Usage()
        let lent = CardFigure(key: .lent, value: rubles(700))
        let empty = CardFigure(key: .balanceState, value: .text("not set up"))
        let whole = ShowCard(type: .worth, day: day, figures: [CardFigure(key: .netWorth, value: rubles(990)), CardFigure(key: .assets, value: rubles(990)), lent])
        let alone = ShowCard(type: .worth, day: day, figures: [empty, lent, CardFigure(key: .noRate, value: .count(1))])
        let total = usage.cardValues.strings(MoneyValue(amount: 700, code: "RUB"))
        
        let sections = item(for: whole, in: usage).sections
        let only = item(for: alone, in: usage).sections
        
        #expect(sections.map(\.title) == [L10n("Assistant.netWorth"), DebtKind.lent.title])
        #expect(sections.first?.figures.map(\.title) == [L10n("Tab.assets")])
        #expect(Set(sections.map(\.id)).count == 2)
        #expect(only.map(\.title) == [DebtKind.lent.title])
        #expect([sections.last, only.first].allSatisfy { $0?.total == total && $0?.notes == [] && $0?.figures == [] && $0?.rows == [] })
    }
    
    @Test func everySignalHasItsOwnGroup() throws {
        let usage = try Usage()
        var netflix = try usage.payment("Netflix", 1_000, first: "2026-10-05")
        netflix.pastPrices = [PastPrice(amount: 800, end: Fixture.day("2026-11-05"))]
        try usage.payments.save(netflix)
        let loan = try usage.debt("Банк", 5_000, due: "2026-11-01")
        let spends = try (0..<12).map { try usage.spend(25, on: "2026-11-\(10 + $0 / 2)", note: "Nikora") }
        let card = ShowCard(type: .signals, day: day, figures: [
            CardFigure(key: .risen, value: .count(1)),
            CardFigure(key: .repeats, value: .count(12)),
            CardFigure(key: .overdueDebts, value: .count(1))
        ], items: [.payment(netflix.id)] + spends.prefix(ShowSignals.groupLimit).map { .spend($0.id) } + [.debt(loan.id)])
        
        let sections = item(for: card, in: usage).sections
        let price = usage.cardValues.strings(MoneyValue(amount: 800, code: "RUB")).full
        
        #expect(sections.map(\.title) == [L10n("Assistant.signal.risen"), L10n("Assistant.signal.repeats"), L10n("Assistant.signal.debts")])
        #expect(sections.map(\.rows.count) == [1, 10, 1])
        #expect(sections.last?.rows.first?.name == "Банк")
        #expect(sections[1].moreTitle == L10n("Assistant.showMore"))
        #expect(sections.map(\.leftNote) == [nil, String(format: L10n("Assistant.countOf"), ShowSignals.groupLimit, 12), nil])
        if case .payment(_, let subtitle)? = sections.first?.rows.first?.content {
            let changed = IncomeDateFormatter(calendar: Fixture.calendar, locale: usage.cardValues.locale).dayText(Fixture.day("2026-11-05"), today: Usage.now)
            #expect(subtitle == String(format: L10n("Assistant.signal.priceBefore"), price, changed))
        } else {
            Issue.record("The risen payment has no row")
        }
        #expect(item(for: ShowCard(type: .signals, day: day), in: usage).emptyText == L10n("Assistant.nothingUnusual"))
    }
    
    @Test func limitsOfAPriceAreShownAboveTheList() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let limit = MoneyValue(amount: 500, code: "RUB")
        let most = MoneyValue(amount: 900, code: "RUB")
        let card = ShowCard(type: .payments, query: ShowQuery(minAmount: limit, maxAmount: most), day: day, figures: [CardFigure(key: .count, value: .count(1))], items: [.payment(netflix.id)])
        var empty = card
        empty.items = []
        
        #expect(item(for: card, in: usage).sections.first?.notes == [
            String(format: L10n("Assistant.atLeast"), usage.cardValues.strings(limit).full),
            String(format: L10n("Assistant.upTo"), usage.cardValues.strings(most).full)
        ])
        #expect(item(for: empty, in: usage).emptyText == CommonTitles().noResults)
    }
    
    // MARK: - Another day
    
    @Test func anOldCardOffersFreshNumbersExceptForSettingsAndImports() throws {
        let usage = try Usage()
        let old = "2026-11-20"
        
        usage.run {
            let refresh = item(for: ShowCard(type: .goals, day: old), in: usage).refresh
            
            #expect(refresh?.op.kind == .show)
            #expect(refresh?.op.type == ShowType.goals.rawValue)
            #expect(item(for: ShowCard(type: .goals, day: day), in: usage).refresh == nil)
            #expect(item(for: ShowCard(type: .settings, day: old), in: usage).refresh == nil)
            #expect(item(for: ShowCard(type: .imports, day: old), in: usage).refresh == nil)
        }
    }
    
    @Test func onlyDebtsOfOneSideAreRefreshed() throws {
        let usage = try Usage()
        let anna = try usage.debt("Анна", 300, kind: .lent)
        let old = "2026-11-20"
        let refresh: (TargetRef?, DebtKind?) -> CardRefreshItem? = { target, kind in
            item(for: ShowCard(type: .debts, target: target, query: ShowQuery(debtKind: kind), day: old), in: usage).refresh
        }
        
        #expect(refresh(nil, nil) == nil)
        #expect(refresh(nil, .lent)?.op.direction == .lent)
        #expect(refresh(.debt(anna.id), nil)?.op.ref == 1)
    }
    
    // MARK: - Balance
    
    @Test func aBalanceThatIsOffIsOfferedAndThenAskedAgain() throws {
        let usage = try Usage()
        let card = ShowCard(type: .balance, day: day, isBalanceOff: true)
        
        let off = item(for: card, in: usage)
        usage.run { usage.balanceSettings.choose(true) }
        let on = item(for: card, in: usage)
        
        #expect(off.emptyText == L10n("Assistant.balanceOff"))
        #expect(off.turnOn?.tap == .turnOnBalance)
        #expect(off.turnOn?.isProminent == true)
        #expect(off.refresh == nil)
        #expect(on.emptyText == nil)
        #expect(on.turnOn == nil)
        #expect(on.refresh?.op.type == ShowType.balance.rawValue)
    }
    
    // MARK: - Settings
    
    @Test func settingsAreValuesAndEndWithAWayToThem() throws {
        let usage = try Usage()
        
        try usage.run {
            let settings = SettingRowFactory()
            let item = item(for: ShowCard(type: .settings, day: day), in: usage)
            let section = try #require(item.sections.first)
            
            #expect(item.shownCount >= settings.items().count)
            #expect(section.title == CommonTitles().settings)
            #expect(section.screen == LinkCard(screen: .settings))
            #expect(section.screenTitle == L10n("PaymentForm.Notifications.openSettings"))
            #expect(section.leftNote == nil)
            #expect(section.rows.map(\.content).contains(.value(title: settings.title(of: .balance), value: L10n("Assistant.off"))))
            
            usage.balanceSettings.choose(true)
            #expect(settings.items().map(\.content).contains(.value(title: settings.title(of: .balance), value: L10n("Assistant.on"))))
        }
    }
    
    // MARK: - Imports
    
    @Test func anImportIsNamedByItsTimeAndRecords() async throws {
        let usage = try Usage()
        let record = ImportRecord(spendIDs: [UUID(), UUID()], incomeIDs: [UUID()], paymentIDs: [], id: UUID(), date: Fixture.moment("2026-11-20", 9), files: ["bank.csv"])
        await usage.importHistory.add(record, from: usage.importHistory.generation)
        
        usage.run {
            let title = DayFormatter(locale: usage.cardValues.locale).stringWithTime(record.date)
            let rows = item(for: ShowCard(type: .imports, day: day), in: usage).sections.flatMap(\.rows)
            
            #expect(rows.map(\.content) == [.record(title: title, subtitle: L10n("\(3) Import.records"))])
        }
    }
    
    // MARK: - Helpers
    
    private func item(for card: ShowCard, in usage: Usage) -> ShowCardItem {
        usage.showCards().item(for: card, id: UUID())
    }
    
    private func payment(_ name: String, _ amount: Decimal, kind: PaymentKind, in usage: Usage) throws -> Payment {
        var payment = Fixture.payment(name: name, kind: kind, amount: amount)
        payment.categoryID = usage.categories.categories(of: CategoryKind(kind)).first?.id
        try usage.payments.save(payment)
        return payment
    }
    
    private func money(_ amount: Decimal) -> MoneyStrings {
        MoneyFormatter(locale: LanguageManager.shared.locale).roundedStrings(amount, code: Usage.baseCode)
    }
    
    private func rubles(_ amount: Decimal) -> FactValue {
        .money(MoneyValue(amount: amount, code: "RUB"))
    }
}
