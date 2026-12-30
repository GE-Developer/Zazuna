//
//  AssistantAdviceToolsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantAdviceToolsTests {
    private let netflix: Payment
    private let paused: Payment
    private let flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-01-01")
    private let cloud = Fixture.payment(name: "Cloud", amount: 100, first: "2026-01-10")
    private let house = Asset(name: "House", amount: 100_000, currencyCode: "USD", category: .realEstate)
    private let car = Asset(name: "Car", amount: 1_000_000, currencyCode: "RUB", category: .vehicles)
    
    init() {
        var netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-01-05")
        var paused = Fixture.payment(name: "YouTube", amount: 500, first: "2026-01-20")
        
        netflix.pastPrices = [PastPrice(amount: 8, end: Fixture.day("2026-11-05"))]
        paused.togglePause(today: Fixture.day("2026-10-01"))
        self.netflix = netflix
        self.paused = paused
    }
    
    // MARK: - Payments
    
    @Test func activePaymentsComeFirstAndPausedOnesStayOutOfTheTotal() throws {
        let snapshot = AssistantSnapshot.reading(payments: [paused, netflix, flat])
        let output = run(AssistantOp(kind: .show, intent: .explain, type: "payments", kinds: [.subscription]), snapshot)
        let section = try #require(output.section)
        
        #expect(section.opLine == "show payments explain: kinds subscription; average cost a month; rows by average cost, high to low, paused last")
        #expect(section.rows == [
            ResultRow(name: "Netflix", codes: ["subscription", "monthly"]),
            ResultRow(name: "YouTube", codes: ["subscription", "monthly", "paused", "not in the total"])
        ])
        #expect(fact("average cost a month in total, active ones only", in: output) == .money(rubles(900)))
        #expect(fact("active subscriptions", in: output) == .count(1))
        #expect(fact("paused subscriptions", in: output) == .count(1))
        #expect(labels(of: "Netflix", in: output) == [
            "status", "average cost a month", "next charge on", "price", "previous price", "price above the previous price by", "price changed on", "share of the total"
        ])
        #expect(labels(of: "YouTube", in: output) == ["status", "average cost a month", "price"])
    }
    
    @Test func aPriceChangeComesWithItsSize() {
        var cheaper = netflix
        var unpriced = netflix
        cheaper.pastPrices = [PastPrice(amount: 14, end: Fixture.day("2026-11-05"))]
        unpriced.amount = nil
        let risen = run(AssistantOp(kind: .show, intent: .explain, type: "payments"), AssistantSnapshot.reading(payments: [netflix]))
        let fallen = run(AssistantOp(kind: .show, intent: .explain, type: "payments"), AssistantSnapshot.reading(payments: [cheaper]))
        let cleared = run(AssistantOp(kind: .show, intent: .explain, type: "payments"), AssistantSnapshot.reading(payments: [unpriced]))
        
        #expect(fact("price above the previous price by", of: "Netflix", in: risen) == .money(MoneyValue(amount: 2, code: "USD")))
        #expect(fact("price below the previous price by", of: "Netflix", in: fallen) == .money(MoneyValue(amount: 4, code: "USD")))
        #expect(fact("previous price", of: "Netflix", in: cleared) == .money(MoneyValue(amount: 8, code: "USD")))
        #expect(!labels(of: "Netflix", in: cleared).contains { $0.hasSuffix("the previous price by") })
    }
    
    @Test func aModeNamesItsOwnFigure() {
        let snapshot = AssistantSnapshot.reading(payments: [netflix, flat])
        let left = run(AssistantOp(kind: .show, type: "payments", mode: .stillToPay), snapshot)
        let paid = run(AssistantOp(kind: .show, type: "payments", mode: .billedSoFar), snapshot)
        
        #expect(left.section?.opLine == "show payments: kinds subscription, bill; left to pay this month; rows by average cost, high to low, paused last")
        #expect(fact("left to pay this month in total, active ones only", in: left) == .money(rubles(0)))
        #expect(fact("paid so far this month in total, active ones only", in: paid) == .money(rubles(30_900)))
        #expect(fact("paid so far this month", of: "Flat", in: paid) == .money(rubles(30_000)))
        #expect(fact("share of the total", of: "Flat", in: paid) == nil)
    }
    
    @Test func theCheapestPaymentIsAskedByOrderAndLimit() throws {
        let snapshot = AssistantSnapshot.reading(payments: [netflix, paused, flat, cloud])
        let output = run(AssistantOp(kind: .show, type: "payments", sort: .smallest, limit: 1), snapshot)
        let card = try #require(show(output))
        
        #expect(card.items == [.payment(cloud.id)])
        #expect(card.query == ShowQuery(sort: .smallest, limit: 1, mode: .timeAdjusted, period: .month))
        #expect(card.figures.first { $0.key == .count }?.value == .count(4))
        #expect(output.section?.rows.map(\.name) == ["Cloud"])
        #expect(output.section?.opLine.hasSuffix("rows by average cost, low to high, paused last; 1 of 4 shown") == true)
    }
    
    @Test func pricesAreLimitedInTheAskedCurrency() throws {
        let water = Fixture.payment(name: "Water", kind: .expense, amount: nil, first: "2026-01-10")
        let snapshot = AssistantSnapshot.reading(payments: [netflix, flat, cloud, water])
        let output = run(AssistantOp(kind: .show, type: "payments", minAmount: "5", maxAmount: "100", currency: "USD"), snapshot)
        let whole = run(AssistantOp(kind: .show, type: "payments"), snapshot)
        let card = try #require(show(output))
        
        #expect(card.items == [.payment(netflix.id)])
        #expect(card.query.minAmount == MoneyValue(amount: 5, code: "USD"))
        #expect(card.query.maxAmount == MoneyValue(amount: 100, code: "USD"))
        #expect(fact("minimum amount", in: output) == .money(MoneyValue(amount: 5, code: "USD")))
        #expect(fact("average cost a month in total, active ones only", in: output) == .money(rubles(900)))
        #expect(fact("active subscriptions and bills without a price, not in the total", in: whole) == .count(1))
    }
    
    // MARK: - Regular income
    
    @Test func pausedIncomesStayOutOfTheTotalToo() {
        let salary = Fixture.plan("Salary", amount: 90_000, first: "2026-09-25")
        let rent = Fixture.plan("Rent", amount: 100, code: "USD", first: "2026-09-10", paused: "2026-11-01")
        let output = run(AssistantOp(kind: .show, type: "plans"), .reading(plans: [rent, salary]))
        
        #expect(output.section?.rows == [
            ResultRow(name: "Salary", codes: ["regular income", "monthly"]),
            ResultRow(name: "Rent", codes: ["regular income", "monthly", "paused", "not in the total"])
        ])
        #expect(fact("average income a month in total, active ones only", in: output) == .money(rubles(90_000)))
        #expect(fact("next income on", of: "Salary", in: output) == .day("2026-12-25"))
        #expect(fact("average income a month", of: "Salary", in: output) == .money(rubles(90_000)))
    }
    
    // MARK: - Assets
    
    @Test func assetsTellTheirSharesAndTheirLastYear() throws {
        let box = Asset(name: "Box", currencyCode: "RUB", category: .other)
        let coin = Asset(name: "Coin", amount: 5, currencyCode: "XYZ", category: .crypto)
        let entries = [
            house.id: [
                Fixture.entry(.income, 700, on: "2025-10-01", category: .rent, code: "USD", assetID: house.id),
                Fixture.entry(.income, 9_600, on: "2026-06-01", category: .rent, code: "USD", assetID: house.id),
                Fixture.entry(.expense, 2_600, on: "2026-07-01", category: .repairs, code: "USD", assetID: house.id)
            ],
            car.id: [Fixture.entry(.expense, 1_200, on: "2026-01-10", category: .fuel, assetID: car.id)]
        ]
        let output = run(AssistantOp(kind: .show, type: "assets"), .reading(assets: [box, car, coin, house], entries: entries))
        let card = try #require(show(output))
        
        #expect(output.section?.opLine == "show assets: rows by value, high to low; values are entered by the user; journal in the period")
        #expect(fact("period", in: output) == .period(from: "2025-12-16", to: "2026-12-15"))
        #expect(card.query == ShowQuery())
        #expect(fact("value of assets in total", in: output) == .money(rubles(10_000_000)))
        #expect(fact("assets without a value, not in the total", in: output) == .count(1))
        #expect(fact("assets without a rate, not in the total", in: output) == .count(1))
        #expect(fact("net in total", in: output) == .money(rubles(628_800)))
        #expect(labels(of: "House", in: output) == ["value", "value in main currency", "share of assets", "journal income", "journal expense", "net", "yield a year"])
        #expect(fact("share of assets", of: "House", in: output) == .percent(90))
        #expect(fact("journal income", of: "House", in: output) == .money(MoneyValue(amount: 9_600, code: "USD")))
        #expect(fact("yield a year", of: "House", in: output) == .percent(7))
        #expect(labels(of: "Car", in: output) == [
            "value", "share of assets", "no income recorded in the journal in the last year", "journal expense", "own cost a month",
            "the journal is younger than a year", "journal kept since"
        ])
        #expect(fact("own cost a month", of: "Car", in: output) == .money(rubles(100)))
        #expect(fact("value", of: "Box", in: output) == .text("not set"))
        #expect(labels(of: "Coin", in: output) == ["value", "no income recorded in the journal in the last year"])
        
        let smallest = run(AssistantOp(kind: .show, type: "assets", sort: .smallest), .reading(assets: [box, car, house]))
        #expect(show(smallest)?.items == [.asset(car.id), .asset(house.id), .asset(box.id)])
        #expect(show(smallest)?.query.sort == .smallest)
    }
    
    @Test(arguments: [
        ([], .percent(10), nil),
        ([(AssetEntryKind.income, AssetEntryCategory.sale)], nil, "sales in the last year"),
        ([(.expense, .purchases)], nil, "purchases in the last year")
    ] as [([(AssetEntryKind, AssetEntryCategory)], FactValue?, String?)])
    func aYieldIsToldOnlyWhenNothingDistortsIt(extra: [(AssetEntryKind, AssetEntryCategory)], yield: FactValue?, reason: String?) {
        let entries = [
            Fixture.entry(.income, 1_000, on: "2025-10-01", category: .rent, code: "USD", assetID: house.id),
            Fixture.entry(.income, 10_000, on: "2026-06-01", category: .rent, code: "USD", assetID: house.id)
        ] + extra.map { Fixture.entry($0.0, 3_000, on: "2026-07-01", category: $0.1, code: "USD", assetID: house.id) }
        let output = detail(of: house, entries: entries)
        
        #expect(fact("yield a year", of: "House", in: output) == yield)
        #expect(show(output)?.figures.first { $0.key == .yield }?.value == yield)
        if let reason {
            #expect(fact(reason, of: "House", in: output) == .money(MoneyValue(amount: 3_000, code: "USD")))
        }
    }
    
    @Test func aYoungJournalHasNoYield() {
        let output = detail(of: house, entries: [Fixture.entry(.income, 10_000, on: "2026-06-01", category: .rent, code: "USD", assetID: house.id)])
        
        #expect(fact("yield a year", of: "House", in: output) == nil)
        #expect(fact("the journal is younger than a year", of: "House", in: output) == .text("yes"))
        #expect(fact("journal kept since", of: "House", in: output) == .day("2026-06-01"))
        #expect(fact("net", of: "House", in: output) == .money(MoneyValue(amount: 10_000, code: "USD")))
    }
    
    @Test func anAskedPeriodCountsOnlyItsOwnEntries() throws {
        let entries = [
            Fixture.entry(.expense, 200, on: "2026-11-20", category: .repairs, assetID: car.id),
            Fixture.entry(.expense, 50, on: "2026-11-02", category: .fuel, assetID: car.id),
            Fixture.entry(.expense, 900, on: "2026-10-02", category: .fuel, assetID: car.id)
        ]
        let output = detail(of: car, entries: entries, from: "2026-11-01", to: "2026-11-30")
        let quiet = detail(of: car, entries: entries, from: "2026-09-01", to: "2026-09-30")
        let card = try #require(show(output))
        
        #expect([card.query.from, card.query.to] == ["2026-11-01", "2026-11-30"])
        #expect(card.items == [.ledgerEntry(entries[0].id), .ledgerEntry(entries[1].id)])
        #expect(fact("journal expense", of: "Car", in: output) == .money(rubles(250)))
        #expect(fact("journal income", of: "Car", in: output) == .money(rubles(0)))
        #expect(fact("journal expense, repairs", of: "Car", in: output) == .money(rubles(200)))
        #expect(fact("journal expense", of: "Car", in: quiet) == .money(rubles(0)))
    }
    
    // MARK: - Net worth
    
    @Test func theNetWorthNamesEveryPartOnce() throws {
        let snapshot = worth(isBalanceOn: true)
        let output = run(AssistantOp(kind: .show, type: "worth"), snapshot)
        let card = try #require(show(output))
        
        #expect(output.section?.opLine == "show worth: values of assets are entered by the user")
        #expect(output.section?.facts == [
            ResultFact(label: "net worth, assets without cash and deposits plus the balance minus debts the user owes", value: .money(rubles(999_000))),
            ResultFact(label: "assets without cash and deposits", value: .money(rubles(1_000_000))),
            ResultFact(label: "balance now", value: .money(rubles(7_700))),
            ResultFact(label: "owed by the user in total", value: .money(rubles(8_700))),
            ResultFact(label: "owed to the user in total", value: .money(rubles(400))),
            ResultFact(label: "cash and deposit assets, may already be in the balance", value: .money(rubles(15_000))),
            ResultFact(label: "saved in goals in total, already part of the balance", value: .money(rubles(5_700)))
        ])
        #expect(card.money(.netWorth) == rubles(999_000))
        #expect(card.money(.cash) == rubles(15_000))
        #expect(card.figures.map(\.key) == [.netWorth, .assets, .balance, .debts, .lent, .cash])
        #expect(card.money(.lent) == rubles(400))
        #expect(!card.isBalanceOff)
    }
    
    @Test func cashWithoutAValueIsNotSaidAsZero() throws {
        var snapshot = worth(isBalanceOn: true)
        snapshot.assets = [car, Asset(name: "Wallet", currencyCode: "RUB", category: .cash)]
        let output = run(AssistantOp(kind: .show, type: "worth"), snapshot)
        let card = try #require(show(output))
        
        #expect(fact("cash and deposit assets, may already be in the balance", in: output) == nil)
        #expect(card.money(.cash) == nil)
    }
    
    @Test func withoutABalanceTheNetWorthSaysSo() throws {
        let output = run(AssistantOp(kind: .show, type: "worth"), worth(isBalanceOn: false))
        let card = try #require(show(output))
        
        #expect(fact("net worth, assets minus debts the user owes, the balance is not counted", in: output) == .money(rubles(1_006_300)))
        #expect(fact("value of assets in total", in: output) == .money(rubles(1_015_000)))
        #expect(fact("balance", in: output) == .text("off"))
        #expect(fact("saved in goals in total", in: output) == .money(rubles(5_700)))
        #expect(card.isBalanceOff)
        #expect(run(AssistantOp(kind: .show, type: "worth"), .reading()).isEmpty)
    }
    
    // MARK: - Signals
    
    @Test func everythingUnusualIsNamedOnce() throws {
        let gyms = ["Gym", "gym "].map { Fixture.payment(name: $0, amount: 3_000, first: "2026-01-05") }
        let water = Fixture.payment(name: "Water", kind: .expense, amount: nil, first: "2026-01-10")
        var spotify = Fixture.payment(name: "Spotify", amount: 20, first: "2026-01-05")
        spotify.pastPrices = [PastPrice(amount: 10, end: Fixture.day("2026-08-01"))]
        let trip = Goal(name: "Trip", currencyCode: "RUB", target: 5_000, deadline: Fixture.day("2026-11-30"))
        let friend = Debt(name: "Friend", kind: .lent, category: .personal, amount: 400, currencyCode: "RUB", dueDate: Fixture.day("2026-12-01"))
        let twice = [
            Fixture.record(.spending, 25, on: "2026-12-10", note: "Nikora"),
            Fixture.record(.spending, 25, on: "2026-12-10", note: "NIKORA")
        ]
        let usual = [
            Fixture.record(.spending, 30, on: "2026-12-10", note: "Nikora"),
            Fixture.record(.spending, 25, on: "2026-12-11", note: "Nikora"),
            Fixture.record(.spending, 9, on: "2026-08-01", note: "Bolt"),
            Fixture.record(.spending, 9, on: "2026-08-01", note: "Bolt")
        ]
        let output = run(AssistantOp(kind: .show, type: "signals"), .reading(
            payments: [netflix, spotify, water] + gyms,
            goals: [trip],
            moves: [GoalMove(goalID: trip.id, amount: 2_600, currencyCode: "RUB", day: Fixture.day("2026-11-02"))],
            debts: [friend],
            spends: twice + usual
        ))
        let card = try #require(show(output))
        
        #expect(card.figures == [
            CardFigure(key: .risen, value: .count(1)),
            CardFigure(key: .twins, value: .count(2)),
            CardFigure(key: .repeats, value: .count(2)),
            CardFigure(key: .overdueGoals, value: .count(1)),
            CardFigure(key: .overdueDebts, value: .count(1)),
            CardFigure(key: .unpriced, value: .count(1))
        ])
        #expect(card.items.first == .payment(netflix.id))
        #expect(Set(card.items[3...4]) == Set(twice.map { TargetRef.spend($0.id) }))
        #expect(card.items.suffix(3) == [.goal(trip.id), .debt(friend.id), .payment(water.id)])
        #expect(fact("price before", of: "Netflix", in: output) == .money(MoneyValue(amount: 8, code: "USD")))
        #expect(fact("possible double charge, times listed", of: "Gym", in: output) == .count(2))
        #expect(output.section?.facts.first { $0.label == "possible double record, times recorded" }?.value == .count(2))
        #expect(labels(of: "Trip", in: output) == ["status", "saved so far", "left", "deadline"])
        #expect(labels(of: "Friend", in: output) == ["status", "still owed to the user", "due date"])
        #expect(fact("price", of: "Water", in: output) == .text("not set"))
    }
    
    @Test func nothingUnusualIsSaid() {
        let output = run(AssistantOp(kind: .show, type: "signals"), .reading(payments: [flat, cloud], spends: [Fixture.record(.spending, 25, on: "2026-12-10", note: "Nikora")]))
        
        #expect(output.isEmpty)
        #expect(show(output)?.figures.isEmpty == true)
        #expect(output.section?.opLine.hasSuffix("; nothing unusual found") == true)
    }
    
    // MARK: - Helpers
    
    private func run(_ op: AssistantOp, _ snapshot: AssistantSnapshot) -> ToolOutput {
        ShowTool().run(op, maps: ContextMaps(), snapshot: snapshot)
    }
    
    private func detail(of asset: Asset, entries: [AssetEntry], from: String = "", to: String = "") -> ToolOutput {
        ShowTool().run(
            AssistantOp(kind: .show, type: "assets", ref: 1, from: from, to: to),
            maps: ContextMaps(assets: [1: asset.id]),
            snapshot: .reading(assets: [asset], entries: [asset.id: entries])
        )
    }
    
    private func worth(isBalanceOn: Bool) -> AssistantSnapshot {
        let deposit = Asset(name: "Deposit", amount: 15_000, currencyCode: "RUB", category: .deposits)
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        return .reading(
            goals: [trip],
            moves: [GoalMove(goalID: trip.id, amount: 5_700, currencyCode: "RUB", day: Fixture.day("2026-11-02"))],
            debts: [Debt(name: "Loan", amount: 8_700, currencyCode: "RUB"), Debt(name: "Friend", kind: .lent, category: .personal, amount: 400, currencyCode: "RUB")],
            assets: [car, deposit],
            balanceRecords: [BalanceRecord(amount: 7_700, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9))],
            balance: BalanceState(baseCode: "RUB", summary: BalanceSummary(amount: 7_700, excludedCount: 0), widget: nil, movement: nil),
            isBalanceOn: isBalanceOn
        )
    }
    
    private func show(_ output: ToolOutput) -> ShowCard? {
        guard case .show(let card)? = output.cards.first else { return nil }
        return card
    }
    
    private func fact(_ label: String, of name: String? = nil, in output: ToolOutput) -> FactValue? {
        let row = name.flatMap { name in output.section?.rows.firstIndex { $0.name == name } }
        guard name == nil || row != nil else { return nil }
        return output.section?.facts.first { $0.label == label && $0.row == row }?.value
    }
    
    private func labels(of name: String, in output: ToolOutput) -> [String] {
        guard let row = output.section?.rows.firstIndex(where: { $0.name == name }) else { return [] }
        return output.section?.facts.filter { $0.row == row }.map(\.label) ?? []
    }
    
    private func rubles(_ amount: Decimal) -> MoneyValue {
        MoneyValue(amount: amount, code: "RUB")
    }
}
