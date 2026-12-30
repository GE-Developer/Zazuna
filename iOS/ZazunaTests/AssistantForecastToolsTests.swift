//
//  AssistantForecastToolsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantForecastToolsTests {
    private let trip = Goal(name: "Trip", currencyCode: "USD", target: 1_000)
    private let car = Goal(name: "Car", currencyCode: "RUB", target: 900_000)
    private let loan = Debt(name: "Car loan", category: .carLoan, amount: 12_000, currencyCode: "RUB")
    private let friend = Debt(name: "Friend", kind: .lent, category: .personal, amount: 5_000, currencyCode: "RUB")
    private let flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-01-01")
    private let netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-01-05")
    private let salary = Fixture.plan("Salary", amount: 90_000, first: "2026-09-05")
    
    // MARK: - Goals
    
    @Test func aPeriodOfGoalsCountsWhatWasPutAsideInIt() throws {
        let moves = [
            GoalMove(goalID: trip.id, amount: 100, currencyCode: "USD", day: Fixture.day("2026-12-02")),
            GoalMove(goalID: trip.id, kind: .withdrawal, amount: 20, currencyCode: "USD", day: Fixture.day("2026-12-05")),
            GoalMove(goalID: car.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-12-10")),
            GoalMove(goalID: car.id, amount: 5_000, currencyCode: "RUB", day: Fixture.day("2026-11-30"))
        ]
        let quiet = Goal(name: "Quiet", currencyCode: "RUB")
        let snapshot = AssistantSnapshot.reading(goals: [trip, car, quiet], moves: moves, incomes: [Fixture.record(.income, 90_000, on: "2026-12-10")])
        let output = ShowTool().run(op(.goals, from: "2026-12-01", to: "2026-12-15"), maps: ContextMaps(), snapshot: snapshot)
        let card = try #require(show(output))
        
        #expect(card.money(.putAside) == rubles(10_000))
        #expect(card.money(.takenOut) == rubles(1_800))
        #expect(card.items == [.goalMove(moves[2].id), .goalMove(moves[1].id), .goalMove(moves[0].id)])
        #expect([card.query.from, card.query.to] == ["2026-12-01", "2026-12-15"])
        #expect(fact("period", in: output) == .period(from: "2026-12-01", to: "2026-12-15"))
        #expect(fact("put aside in the period", in: output) == .money(rubles(10_000)))
        #expect(fact("put aside in the period", of: "Trip", in: output) == .money(MoneyValue(amount: 100, code: "USD")))
        #expect(fact("put aside in the period", of: "Quiet", in: output) == nil)
        
        let whole = try #require(show(ShowTool().run(op(.goals, span: .all), maps: ContextMaps(), snapshot: snapshot)))
        let sinceIncome = try #require(show(ShowTool().run(op(.goals, span: .sinceIncome), maps: ContextMaps(), snapshot: snapshot)))
        
        #expect(whole.query.from == "2026-11-30")
        #expect(whole.money(.putAside) == rubles(15_000))
        #expect(sinceIncome.query.from == "2026-12-10")
        #expect(sinceIncome.items == [.goalMove(moves[2].id)])
    }
    
    @Test func aGoalOfTheListSaysWhatIsNeededAndWhatIsPutAsideLately() {
        let summer = Goal(name: "Summer", currencyCode: "RUB", target: 9_000, deadline: Fixture.day("2027-06-30"))
        let saved = [GoalMove(goalID: summer.id, amount: 3_000, currencyCode: "RUB", day: Fixture.day("2026-11-01"))]
        let output = ShowTool().run(op(.goals), maps: ContextMaps(), snapshot: .reading(goals: [summer, car], moves: saved))
        
        #expect(fact("need a month", of: "Summer", in: output) == .money(rubles(1_000)))
        #expect(fact("put aside a month lately", of: "Summer", in: output) == .money(rubles(1_000)))
        #expect(fact("put aside a month lately", of: "Car", in: output) == nil)
    }
    
    @Test func theAskedAmountGivesTheMonthAGoalIsReached() throws {
        let saved = GoalMove(goalID: trip.id, amount: 400, currencyCode: "USD", day: Fixture.day("2026-11-01"))
        let snapshot = AssistantSnapshot.reading(goals: [trip], moves: [saved])
        let maps = ContextMaps(goals: [1: trip.id])
        let dollars = ShowTool().run(op(.goals, ref: 1, date: "2027-06-30", amount: "250"), maps: maps, snapshot: snapshot)
        let euros = ShowTool().run(op(.goals, ref: 1, amount: "100", currency: "EUR"), maps: maps, snapshot: snapshot)
        let unknown = ShowTool().run(op(.goals, ref: 1, amount: "100", currency: "XYZ"), maps: maps, snapshot: snapshot)
        let plain = ShowTool().run(op(.goals, ref: 1), maps: maps, snapshot: snapshot)
        
        #expect(fact("asked amount a month", of: "Trip", in: dollars) == .money(MoneyValue(amount: 250, code: "USD")))
        #expect(fact("months at the asked amount", of: "Trip", in: dollars) == .count(3))
        #expect(fact("reached in", of: "Trip", in: dollars) == .month("2027-03"))
        #expect(fact("need a month by the asked date", of: "Trip", in: dollars) == .money(MoneyValue(amount: 100, code: "USD")))
        #expect(show(dollars)?.query == ShowQuery(date: "2027-06-30", amount: MoneyValue(amount: 250, code: "USD")))
        #expect(fact("months at the asked amount", of: "Trip", in: euros) == .count(6))
        #expect(fact("months at the asked amount", of: "Trip", in: unknown) == nil)
        #expect(unknown.section?.opLine == "show goals: {0}; no exchange rate for XYZ")
        #expect(fact("put aside a month lately", of: "Trip", in: plain) == .money(MoneyValue(amount: Decimal(400) / 3, code: "USD")))
        #expect(fact("reached in, at the pace of late", of: "Trip", in: plain) == .month("2027-05"))
        #expect(fact("reached in, at the pace of late", of: "Trip", in: dollars) == nil)
    }
    
    // MARK: - Debts
    
    @Test func theAskedAmountSaysWhenADebtOfEitherSideIsRepaid() {
        let payments = [
            loan.id: [DebtPayment(debtID: loan.id, amount: 3_800, currencyCode: "RUB", day: Fixture.day("2026-11-01"))],
            friend.id: [DebtPayment(debtID: friend.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-11-01"))]
        ]
        let snapshot = AssistantSnapshot.reading(debts: [loan, friend], debtPayments: payments)
        let maps = ContextMaps(debts: [1: loan.id, 2: friend.id])
        let borrowed = ShowTool().run(op(.debts, ref: 1, amount: "500"), maps: maps, snapshot: snapshot)
        let lent = ShowTool().run(op(.debts, ref: 2, date: "2027-03-31", amount: "500"), maps: maps, snapshot: snapshot)
        let plain = ShowTool().run(op(.debts, ref: 2, date: "2027-03-31"), maps: maps, snapshot: snapshot)
        
        #expect(fact("months at the asked amount", of: "Car loan", in: borrowed) == .count(17))
        #expect(fact("reached in", of: "Car loan", in: borrowed) == .month("2028-05"))
        #expect(fact("interest", of: "Car loan", in: borrowed) == .text("not counted"))
        #expect(labels(of: lent) == [
            "status", "still owed to the user", "amount", "paid back to the user",
            "asked amount a month", "months at the asked amount", "reached in"
        ])
        #expect(fact("months at the asked amount", of: "Friend", in: lent) == .count(8))
        #expect(fact("reached in", of: "Friend", in: lent) == .month("2027-08"))
        #expect(show(lent)?.query == ShowQuery(amount: rubles(500)))
        #expect(show(lent)?.figures.contains { $0.key == .needByAsked } == false)
        #expect(labels(of: plain) == ["status", "still owed to the user", "amount", "paid back to the user"])
    }
    
    @Test func aPeriodOfDebtsKeepsTheSidesApart() {
        let payments = [
            loan.id: [DebtPayment(debtID: loan.id, amount: 500, currencyCode: "RUB", day: Fixture.day("2026-12-01"))],
            friend.id: [
                DebtPayment(debtID: friend.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-12-14")),
                DebtPayment(debtID: friend.id, amount: 300, currencyCode: "RUB", day: Fixture.day("2026-10-14"))
            ]
        ]
        let snapshot = AssistantSnapshot.reading(debts: [loan, friend], debtPayments: payments)
        let december = ShowTool().run(op(.debts, from: "2026-12-01", to: "2026-12-15"), maps: ContextMaps(), snapshot: snapshot)
        let october = ShowTool().run(op(.debts, from: "2026-10-01", to: "2026-10-31"), maps: ContextMaps(), snapshot: snapshot)
        
        #expect(shows(december).map(\.query.debtKind) == [.borrowed, .lent])
        #expect(shows(december).map { $0.money(.paidBack) } == [rubles(500), rubles(1_000)])
        #expect(fact("repaid by the user in the period", in: december) == .money(rubles(500)))
        #expect(fact("repaid to the user in the period", in: december) == .money(rubles(1_000)))
        #expect(december.section?.facts.filter { $0.label == "period" }.count == 1)
        #expect(shows(october).map(\.query.debtKind) == [.lent])
        #expect(fact("repaid by the user in the period", in: october) == .money(rubles(0)))
    }
    
    // MARK: - Upcoming
    
    @Test func aPaymentThatComesTwiceIsOneRowWithItsTotal() throws {
        let output = ShowTool().run(op(.upcoming, days: 63), maps: ContextMaps(), snapshot: .reading(payments: [netflix], plans: [Fixture.plan(amount: nil, first: "2026-12-20")]))
        let card = try #require(show(output))
        
        #expect(output.section?.rows.map(\.codes) == [["regular income"], ["subscription", "unpaid"]])
        #expect(fact("next charge on", of: "Netflix", in: output) == .day("2027-01-05"))
        #expect(fact("next charge", of: "Netflix", in: output) == .money(MoneyValue(amount: 10, code: "USD")))
        #expect(fact("times", of: "Netflix", in: output) == .count(2))
        #expect(fact("total", of: "Netflix", in: output) == .money(MoneyValue(amount: 20, code: "USD")))
        #expect(fact("unpaid payments in total", in: output) == .money(rubles(1_800)))
        #expect(fact("days ahead", in: output) == .count(63))
        #expect(card.items.count == 4)
        #expect(card.query == ShowQuery(days: 63))
    }
    
    @Test(arguments: [
        (AssistantOp(kind: .show, type: "upcoming"), "2026-12-15", "2026-12-21"),
        (AssistantOp(kind: .show, type: "upcoming", days: 900), "2026-12-15", "2027-12-15"),
        (AssistantOp(kind: .show, type: "upcoming", from: "2027-01-01", to: "2027-01-31"), "2027-01-01", "2027-01-31"),
        (AssistantOp(kind: .show, type: "upcoming", from: "2026-12-01", to: "2026-12-31"), "2026-12-15", "2026-12-31"),
        (AssistantOp(kind: .show, type: "upcoming", from: "2026-11-01", to: "2026-11-30"), "2026-12-15", "2026-12-21")
    ])
    func upcomingLooksOnlyAheadAndAtMostAYear(op: AssistantOp, from: String, to: String) {
        let output = ShowTool().run(op, maps: ContextMaps(), snapshot: .reading())
        
        #expect(fact("period", in: output) == .period(from: from, to: to))
    }
    
    @Test func aPaymentWithoutAnAmountIsNamedBesideTheTotal() {
        let water = Fixture.payment(name: "Water", kind: .expense, amount: nil, first: "2026-01-18")
        let output = ShowTool().run(op(.upcoming), maps: ContextMaps(), snapshot: .reading(payments: [water]))
        
        #expect(fact("unpaid payments without an amount, left out of the total", in: output) == .count(1))
        #expect(fact("amount", of: "Water", in: output) == nil)
    }
    
    // MARK: - Outlook
    
    @Test func theOutlookNamesTheLowestDayUntilTheIncome() throws {
        let output = ShowTool().run(op(.outlook), maps: ContextMaps(), snapshot: outlook(correctedOn: "2026-12-10"))
        let card = try #require(show(output))
        
        #expect(output.section?.opLine == "show outlook: payments and incomes until the day; goal and debt payments are not counted")
        #expect(output.section?.facts.filter { $0.row == nil } == [
            ResultFact(label: "until", value: .day("2027-01-04")),
            ResultFact(label: "days until then", value: .count(20)),
            ResultFact(label: "balance now", value: .money(rubles(50_000))),
            ResultFact(label: "payments to come", value: .money(rubles(30_000))),
            ResultFact(label: "expected incomes", value: .money(rubles(0))),
            ResultFact(label: "lowest balance until then, payments and expected incomes only", value: .money(rubles(20_000))),
            ResultFact(label: "lowest balance until then, payments and expected incomes only, on", value: .day("2027-01-01")),
            ResultFact(label: "balance on that day", value: .money(rubles(20_000))),
            ResultFact(label: "free a day until then", value: .money(rubles(1_000))),
            ResultFact(label: "money lasts until then", value: .text("yes"))
        ])
        #expect(fact("due on", of: "Flat", in: output) == .day("2027-01-01"))
        #expect(card.items == [.charge(payment: flat.id, day: "2027-01-01")])
        #expect(card.query == ShowQuery())
    }
    
    @Test func anAskedAmountIsJudgedAtTheLowestPoint() {
        let snapshot = outlook(correctedOn: "2026-12-10")
        let fits = ShowTool().run(op(.outlook, amount: "200", currency: "EUR"), maps: ContextMaps(), snapshot: snapshot)
        let misses = ShowTool().run(op(.outlook, amount: "25000"), maps: ContextMaps(), snapshot: snapshot)
        let unknown = ShowTool().run(op(.outlook, amount: "200", currency: "XYZ"), maps: ContextMaps(), snapshot: snapshot)
        
        #expect(fact("asked amount", in: fits) == .money(MoneyValue(amount: 200, code: "EUR")))
        #expect(fact("lowest balance after the asked amount", in: fits) == .money(rubles(0)))
        #expect(fact("asked amount fits", in: fits) == .text("yes"))
        #expect(fact("short by", in: fits) == nil)
        #expect(fact("asked amount fits", in: misses) == .text("no"))
        #expect(fact("short by", in: misses) == .money(rubles(5_000)))
        #expect(show(misses)?.query.amount == rubles(25_000))
        #expect(unknown.section?.opLine.hasSuffix("; no exchange rate for XYZ") == true)
        #expect(fact("asked amount fits", in: unknown) == nil)
        #expect(fact("money lasts until then", in: unknown) == .text("yes"))
        #expect(fact("money lasts until then", in: fits) == nil)
    }
    
    @Test func withoutAnAskedAmountTheOutlookSaysWhetherTheMoneyLasts() {
        let days = (16...30).map { "2026-11-\($0)" } + (1...15).map { String(format: "2026-12-%02d", $0) }
        let daily = days.map { Fixture.record(.spending, 1_500, on: $0) }
        let output = ShowTool().run(op(.outlook), maps: ContextMaps(), snapshot: outlook(correctedOn: "2026-12-10", spends: daily))
        
        #expect(fact("money lasts until then", in: output) == .text("no"))
        #expect(fact("short by", in: output) == .money(rubles(10_000)))
        #expect(fact("lowest balance after the asked amount", in: output) == nil)
    }
    
    @Test func anIncomeNotMarkedReceivedIsNamedAndChangesTheVerdict() {
        let output = ShowTool().run(op(.outlook, amount: "25000"), maps: ContextMaps(), snapshot: outlook(correctedOn: "2026-12-01"))
        
        #expect(fact("asked amount fits", in: output) == .text("only with the expected income"))
        #expect(output.section?.rows.first == ResultRow(name: "Salary", codes: ["regular income", "not marked received"]))
        #expect(fact("expected income not marked received", of: "Salary", in: output) == .money(rubles(90_000)))
        #expect(fact("expected on", of: "Salary", in: output) == .day("2026-12-05"))
        #expect(show(output)?.items.first == .expected(plan: salary.id, day: "2026-12-05"))
    }
    
    @Test func theUsualPaceLeavesOutLargePurchasesAndNamesThem() {
        let days = (16...30).map { "2026-11-\($0)" } + (1...15).map { String(format: "2026-12-%02d", $0) }
        let daily = days.map { Fixture.record(.spending, 100, on: $0) }
        let sofa = Fixture.record(.spending, 40_000, on: "2026-12-01", note: "Sofa")
        let output = ShowTool().run(op(.outlook), maps: ContextMaps(), snapshot: outlook(correctedOn: "2026-12-10", spends: daily + [sofa]))
        
        #expect(fact("usual one-time spending a day", in: output) == .money(rubles(100)))
        #expect(fact("lowest balance until then, with usual one-time spending", in: output) == .money(rubles(18_000)))
        #expect(fact("lowest balance until then, with usual one-time spending, on", in: output) == .day("2027-01-04"))
        #expect(fact("large purchases left out of the usual pace", in: output) == .count(1))
        #expect(fact("large purchase left out of the usual pace", of: "Sofa", in: output) == .money(rubles(40_000)))
    }
    
    @Test func withoutABalanceOnlyPaymentsAndIncomesAreTold() {
        var off = outlook(correctedOn: "2026-12-10")
        off.isBalanceOn = false
        var empty = off
        empty.isBalanceOn = true
        empty.balance = nil
        empty.balanceRecords = []
        let outputs = [off, empty].map { ShowTool().run(op(.outlook, amount: "100"), maps: ContextMaps(), snapshot: $0) }
        
        #expect(outputs.map { fact("balance", in: $0) } == [.text("off"), .text("not set up")])
        #expect(outputs.map { show($0)?.isBalanceOff } == [true, false])
        #expect(outputs.allSatisfy { fact("payments to come", in: $0) == .money(rubles(30_000)) })
        #expect(outputs.allSatisfy { fact("asked amount fits", in: $0) == nil && show($0)?.money(.lowest) == nil })
        #expect(outputs.allSatisfy { !$0.isEmpty })
    }
    
    @Test func aBalanceStillBeingCountedIsNotOneWithoutARate() {
        let state = { (amount: Decimal?, code: String) in
            BalanceState(baseCode: code, summary: BalanceSummary(amount: amount, excludedCount: 1), widget: nil, movement: nil)
        }
        let outputs = [nil, state(nil, "RUB"), state(50_000, "XYZ")].map { balance in
            var snapshot = outlook(correctedOn: "2026-12-10")
            snapshot.balance = balance
            return ShowTool().run(op(.outlook), maps: ContextMaps(), snapshot: snapshot)
        }
        
        #expect(outputs.map { fact("balance", in: $0) } == [.text("not computed yet"), .text("no exchange rate"), .text("no exchange rate")])
        #expect(outputs.allSatisfy { fact("balance now", in: $0) == nil && show($0)?.isBalanceOff == false })
    }
    
    // MARK: - Rates
    
    @Test func aRateIsToldInTheDirectionThatReadsWell() {
        let euros = ShowTool().run(op(.rate, amount: "50", currency: "eur"), maps: ContextMaps(), snapshot: .reading())
        let dollars = ShowTool().run(op(.rate, amount: "900", toCurrency: "USD"), maps: ContextMaps(), snapshot: .reading())
        
        #expect(euros.section?.facts.dropLast() == [
            ResultFact(label: "asked amount", value: .money(MoneyValue(amount: 50, code: "EUR"))),
            ResultFact(label: "converted", value: .money(rubles(5_000))),
            ResultFact(label: "one EUR", value: .money(rubles(100)))
        ])
        #expect(euros.section?.facts.last?.label == "rates updated on")
        #expect(fact("converted", in: dollars) == .money(MoneyValue(amount: 10, code: "USD")))
        #expect(fact("one USD", in: dollars) == .money(rubles(90)))
        #expect(show(dollars)?.query == ShowQuery(amount: rubles(900), toCurrency: "USD"))
    }
    
    @Test func theMainCurrencyIsPricedInAnotherOne() {
        let output = ShowTool().run(op(.rate, currency: "RUB"), maps: ContextMaps(), snapshot: .reading())
        var traveller = AssistantSnapshot.reading()
        traveller.entryCode = "EUR"
        
        #expect(!output.isEmpty)
        #expect(show(output)?.query == ShowQuery(amount: rubles(1), toCurrency: "USD"))
        #expect(fact("one USD", in: output) == .money(rubles(90)))
        #expect(show(ShowTool().run(op(.rate, currency: "RUB"), maps: ContextMaps(), snapshot: traveller))?.query.toCurrency == "EUR")
    }
    
    @Test func aPairWithoutARateIsEmpty() {
        let outputs = [op(.rate, currency: "XYZ"), op(.rate, currency: "bitcoin")].map { ShowTool().run($0, maps: ContextMaps(), snapshot: .reading()) }
        
        #expect(outputs.allSatisfy { $0.isEmpty })
        #expect(outputs.map { $0.section?.opLine } == [
            "show rate: no exchange rate for XYZ",
            "show rate: no exchange rate for this currency"
        ])
    }
    
    // MARK: - Helpers
    
    private func op(
        _ type: ShowType,
        ref: Int = 0,
        from: String = "",
        to: String = "",
        span: OpSpan? = nil,
        date: String = "",
        days: Int = 0,
        amount: String = "",
        currency: String = "",
        toCurrency: String = ""
    ) -> AssistantOp {
        AssistantOp(kind: .show, type: type.rawValue, ref: ref, from: from, to: to, span: span, date: date, days: days, amount: amount, currency: currency, toCurrency: toCurrency)
    }
    
    private func outlook(correctedOn day: String, spends: [Spend] = []) -> AssistantSnapshot {
        .reading(
            payments: [flat, netflix],
            plans: [salary],
            balanceRecords: [BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment(day, 9))],
            balance: BalanceState(baseCode: "RUB", summary: BalanceSummary(amount: 50_000, excludedCount: 0), widget: nil, movement: nil),
            isBalanceOn: true,
            spends: spends
        )
    }
    
    private func shows(_ output: ToolOutput) -> [ShowCard] {
        output.cards.compactMap { card in
            guard case .show(let show) = card else { return nil }
            return show
        }
    }
    
    private func show(_ output: ToolOutput) -> ShowCard? {
        shows(output).first
    }
    
    private func fact(_ label: String, of name: String? = nil, in output: ToolOutput) -> FactValue? {
        let row = name.flatMap { name in output.section?.rows.firstIndex { $0.name == name } }
        guard name == nil || row != nil else { return nil }
        return output.section?.facts.first { $0.label == label && $0.row == row }?.value
    }
    
    private func labels(of output: ToolOutput) -> [String] {
        output.section?.facts.map(\.label) ?? []
    }
    
    private func rubles(_ amount: Decimal) -> MoneyValue {
        MoneyValue(amount: amount, code: "RUB")
    }
}
