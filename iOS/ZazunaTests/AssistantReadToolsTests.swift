//
//  AssistantReadToolsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantReadToolsTests {
    private var categories: [PaymentCategory] {
        [
            PaymentCategory(id: rent, kind: .expense, sortOrder: 0),
            PaymentCategory(id: food, kind: .spending, sortOrder: 0),
            PaymentCategory(id: taxi, kind: .spending, sortOrder: 1),
            PaymentCategory(id: salary, kind: .income, sortOrder: 0)
        ]
    }
    
    private var names: [UUID: String] {
        [food: "Food", taxi: "Taxi", rent: "Rent", salary: "Salary"]
    }
    
    private var snapshot: AssistantSnapshot {
        .reading(categories: categories, categoryNames: names, payments: [netflix, flat], spends: spends, incomes: incomes)
    }
    
    private var convert: TotalsCalculator.Conversion {
        snapshot.currency.conversion
    }
    
    private let food = UUID()
    private let taxi = UUID()
    private let rent = UUID()
    private let salary = UUID()
    private let today = Fixture.moment("2026-12-15", 15)
    private let netflix = Fixture.payment(name: "Netflix", amount: 10, code: "USD", first: "2026-01-05")
    private let flat: Payment
    private let spends: [Spend]
    private let incomes: [Spend]
    
    init() {
        var flat = Fixture.payment(name: "Flat", kind: .expense, amount: 30_000, first: "2026-01-01")
        flat.categoryID = rent
        self.flat = flat
        spends = [
            Fixture.record(.spending, 1_000, on: "2026-11-03", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 500, on: "2026-11-10", note: "Nikora", categoryID: food),
            Fixture.record(.spending, 300, on: "2026-11-12", note: "Bolt", categoryID: taxi),
            Fixture.record(.spending, 200, on: "2026-11-20", note: "Bolt", categoryID: taxi),
            Fixture.record(.spending, 800, on: "2026-10-05", note: "Spar", categoryID: food),
            Fixture.record(.spending, 400, on: "2026-12-02", note: "Nikora", categoryID: food)
        ]
        incomes = [Fixture.record(.income, 90_000, on: "2026-11-05", note: "Salary", categoryID: salary)]
    }
    
    private func show(_ output: ToolOutput) -> ShowCard? {
        guard case .show(let card)? = output.cards.first else { return nil }
        return card
    }
    
    private func shows(_ output: ToolOutput) -> [ShowCard] {
        output.cards.compactMap { card in
            guard case .show(let show) = card else { return nil }
            return show
        }
    }
    
    private func search(_ output: ToolOutput) -> SearchCard? {
        guard case .search(let card)? = output.cards.first else { return nil }
        return card
    }
    
    private func figure(_ key: CardFigureKey, in card: ShowCard?) -> FactValue? {
        card?.figures.first { $0.key == key }?.value
    }
    
    private func money(_ amount: Decimal, _ code: String = Usage.baseCode) -> FactValue {
        .money(MoneyValue(amount: amount, code: code))
    }
    
    private func op(_ type: ShowType, ref: Int = 0, intent: OpIntent = .none) -> AssistantOp {
        AssistantOp(kind: .show, intent: intent, type: type.rawValue, ref: ref)
    }
    
    @Test func searchTotalsEqualDynamicsForWholeMonths() {
        let months = CashflowCalculator(calendar: Fixture.calendar).months(
            payments: [netflix, flat],
            spends: spends,
            incomes: incomes,
            categories: categories,
            today: today,
            baseCode: Usage.baseCode,
            convert: convert
        )
        
        for month in ["2026-10", "2026-11"] {
            let start = Fixture.day(month + "-01")
            let end = Fixture.calendar.date(byAdding: DateComponents(month: 1, day: -1), to: start) ?? start
            let card = search(SearchTool().run(SearchQuery(from: month + "-01", to: Fixture.calendar.dayString(from: end)), snapshot: snapshot))
            let flow = months.first { $0.start == start }
            
            #expect(card?.total == flow?.outgoing.amount)
            #expect((card?.income ?? 0) == flow?.income.amount)
        }
        #expect(months.first { $0.start == Fixture.day("2026-11-01") }?.outgoing.amount == Decimal(1_000 + 500 + 300 + 200 + 900 + 30_000))
    }
    
    @Test func searchCardsKeepIdsGroupsAndTheComparison() {
        let query = SearchQuery(intent: .compare, kinds: [.spending], from: "2026-11-01", to: "2026-11-30", group: .category)
        let output = SearchTool().run(query, snapshot: snapshot)
        let card = search(output)
        
        #expect(card?.total == Decimal(2_000))
        #expect(card?.count == 4)
        #expect(card?.comparison == SearchComparison(from: "2026-10-01", to: "2026-10-31", total: 800))
        #expect(card?.groups.map(\.key) == [food.uuidString, taxi.uuidString])
        #expect(card?.groups.map(\.label) == ["Food", "Taxi"])
        #expect(card?.groups.map(\.compareTotal) == [800, 0])
        #expect(card?.records == spends.filter { $0.day >= Fixture.day("2026-11-01") && $0.day < Fixture.day("2026-12-01") }.sorted { $0.day > $1.day }.map { TargetRef.spend($0.id) })
        #expect(card?.day == "2026-12-15")
    }
    
    @Test func aYearByMonthKeepsEveryMonthAndCountsAllItsRecords() {
        let year = (1...12).flatMap { month in
            [5, 10].map { Fixture.record(.spending, 100, on: String(format: "2026-%02d-%02d", month, $0)) }
        }
        let query = SearchQuery(from: "2026-01-01", to: "2026-12-31", group: .month)
        let card = search(SearchTool().run(query, snapshot: .reading(spends: year)))
        let list = SearchTool().records(of: query, snapshot: .reading(spends: year))
        
        #expect(card?.groups.count == 12)
        #expect(card?.records.count == 20)
        #expect(card?.recordCount == 24)
        #expect(list.refs.count == 24)
        #expect(list.total == card?.total)
    }
    
    @Test func searchFindsNothingAsEmpty() {
        let output = SearchTool().run(SearchQuery(intent: .find, words: ["Pizza"]), snapshot: snapshot)
        
        #expect(output.isEmpty)
        #expect(search(output)?.count == 0)
        #expect(output.section?.opLine.hasSuffix("nothing found") == true)
    }
    
    @Test func searchQueryMapsIndexesAndDropsBadValues() {
        let maps = ContextMaps(categories: [1: food, 2: taxi], payments: [1: netflix.id])
        let op = AssistantOp(
            kind: .search,
            intent: .find,
            kinds: [.spending],
            categories: [2, 8],
            payments: [1],
            words: [" taxi ", ""],
            from: "2026-11-01",
            to: "2026-13-40",
            compareFrom: "1990-01-01",
            minAmount: "12.5",
            maxAmount: "12,5",
            group: .place
        )
        let query = SearchTool.query(of: op, maps: maps, today: today, calendar: Fixture.calendar)
        
        #expect(query.intent == .find)
        #expect(query.categoryIDs == [taxi])
        #expect(query.paymentIDs == [netflix.id])
        #expect(query.words == ["taxi"])
        #expect(query.from == "2026-11-01")
        #expect(query.to.isEmpty)
        #expect(query.compareFrom.isEmpty)
        #expect(query.minAmount == Decimal(string: "12.5"))
        #expect(query.maxAmount == nil)
        #expect(query.group == .place)
        #expect(query.preset == nil)
        #expect(SearchTool.query(of: AssistantOp(kind: .search, intent: .list), maps: maps, today: today, calendar: Fixture.calendar).intent == .total)
    }
    
    @Test func paymentsHeaderEqualsTheTab() {
        let output = ShowTool().run(AssistantOp(kind: .show, type: "payments", mode: .stillToPay, period: .year), maps: ContextMaps(), snapshot: snapshot)
        let card = show(output)
        let summary = TotalsCalculator(calendar: Fixture.calendar).summary(of: [netflix, flat], mode: .stillToPay, period: .year, today: today, convert: convert)
        let average = show(ShowTool().run(op(.payments), maps: ContextMaps(), snapshot: snapshot))
        
        #expect(figure(.total, in: card) == money(summary.amount))
        #expect(card?.query == ShowQuery(kinds: [], mode: .stillToPay, period: .year))
        #expect(card?.items == [.payment(flat.id), .payment(netflix.id)])
        #expect(output.section?.rows.map(\.name) == ["Flat", "Netflix"])
        #expect(figure(.total, in: average) == money(Decimal(30_000 + 900)))
        #expect(average?.query.mode == .timeAdjusted)
        #expect(show(ShowTool().run(AssistantOp(kind: .show, type: "payments", kinds: [.subscription]), maps: ContextMaps(), snapshot: snapshot))?.items == [.payment(netflix.id)])
        #expect(show(ShowTool().run(AssistantOp(kind: .show, type: "payments", mode: .billedSoFar, period: .day), maps: ContextMaps(), snapshot: snapshot))?.query.mode == .stillToPay)
    }
    
    @Test func paymentDetailEqualsTheDetailScreen() {
        var ending = netflix
        ending.lastBillDate = Fixture.day("2027-03-05")
        let snapshot = AssistantSnapshot.reading(payments: [ending])
        let card = show(ShowTool().run(op(.payments, ref: 1), maps: ContextMaps(payments: [1: ending.id]), snapshot: snapshot))
        let history = PaymentHistoryCalculator(calendar: Fixture.calendar).history(of: ending, today: today)
        
        #expect(card?.target == .payment(ending.id))
        #expect(figure(.status, in: card) == .text("active"))
        #expect(figure(.nextCharge, in: card) == .day("2027-01-05"))
        #expect(figure(.endDate, in: card) == .day("2027-03-05"))
        #expect(figure(.chargesLeft, in: card) == .count(3))
        #expect(figure(.sumLeft, in: card) == money(30, "USD"))
        #expect(figure(.totalPaid, in: card) == history.totalSpent.map { money($0, "USD") })
        #expect(card?.items.first == .charge(payment: ending.id, day: "2026-12-05"))
        #expect(card?.items.count == 5)
        #expect(ShowTool().run(op(.payments, ref: 4), maps: ContextMaps(payments: [4: UUID()]), snapshot: snapshot).isEmpty)
    }
    
    @Test func plansAndExpectedEqualTheIncomeTab() {
        let plan = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-25")
        let side = Fixture.plan("Аренда", amount: 100, code: "USD", first: "2026-09-10", order: 1)
        let received = Fixture.record(.income, 90_000, on: "2026-11-25", plan: plan, planDay: "2026-11-25", planAmount: 90_000)
        let snapshot = AssistantSnapshot.reading(plans: [plan, side], incomes: [received])
        let schedule = IncomeScheduleCalculator(calendar: Fixture.calendar)
        let expected = schedule.expected(of: [plan, side], received: [received], today: today)
        let total = schedule.summary(of: expected, baseCode: Usage.baseCode, convert: convert)
        let plans = show(ShowTool().run(op(.plans), maps: ContextMaps(), snapshot: snapshot))
        let expectedCard = show(ShowTool().run(op(.expected), maps: ContextMaps(), snapshot: snapshot))
        let summary = TotalsCalculator(calendar: Fixture.calendar).summary(of: [plan, side], period: .month, today: today, convert: convert)
        
        #expect(figure(.total, in: plans) == money(summary.amount))
        #expect(plans?.items == [.plan(plan.id), .plan(side.id)])
        #expect(expectedCard?.items == expected.map { TargetRef.expected(plan: $0.plan.id, day: Fixture.calendar.dayString(from: $0.date)) })
        #expect(expectedCard?.items.count == 2)
        #expect(figure(.expected, in: expectedCard) == money(total.amount))
    }
    
    @Test func upcomingEqualsTheWidgetDues() {
        var paid = netflix
        paid.firstBillDate = Fixture.day("2026-01-16")
        paid.setPaidAmount(11, on: Fixture.day("2026-12-16"))
        let snapshot = AssistantSnapshot.reading(payments: [paid, flat], plans: [Fixture.plan(first: "2026-09-20")])
        let output = ShowTool().run(AssistantOp(kind: .show, type: "upcoming", days: 7), maps: ContextMaps(), snapshot: snapshot)
        let card = show(output)
        let source = WidgetSource(payments: [paid, flat], isPremium: true, premiumUntil: nil, languageID: "ru", accentColor: .hamster, baseCode: Usage.baseCode, rates: Fixture.rates, spends: nil, balance: nil)
        let dues = WidgetSnapshotBuilder(calendar: Fixture.calendar).snapshot(of: source, now: today).dues.filter { $0.day >= "2026-12-15" && $0.day < "2026-12-22" }
        
        #expect(dues.map(\.day) == ["2026-12-16"])
        #expect(card?.items == [.charge(payment: paid.id, day: "2026-12-16"), .expected(plan: snapshot.plans[0].id, day: "2026-12-20")])
        #expect(card?.query.days == 7)
        #expect(figure(.total, in: card) == money(0))
        #expect(figure(.income, in: card) == money(90_000))
        #expect(output.section?.rows.first == ResultRow(name: "Netflix", codes: ["subscription", "paid"]))
    }
    
    @Test func goalsEqualGoalTotals() {
        let trip = Goal(name: "Trip", currencyCode: "USD", target: 1_000, deadline: Fixture.day("2027-06-30"))
        let car = Goal(name: "Car", currencyCode: "RUB", target: 900_000)
        let moves = [
            GoalMove(goalID: trip.id, amount: 400, currencyCode: "USD", day: Fixture.day("2026-11-01")),
            GoalMove(goalID: car.id, amount: 90_000, currencyCode: "RUB", day: Fixture.day("2026-10-01"))
        ]
        let snapshot = AssistantSnapshot.reading(goals: [trip, car], moves: moves)
        let card = show(ShowTool().run(op(.goals), maps: ContextMaps(), snapshot: snapshot))
        let calculator = GoalCalculator(calendar: Fixture.calendar)
        let need = calculator.monthlyNeed(of: trip, saved: 400, today: today)
        let totals = GoalTotals()
        
        #expect(figure(.saved, in: card) == money(totals.saved([(goal: trip, saved: 400), (goal: car, saved: 90_000)], convert: convert).amount))
        #expect(figure(.saved, in: card) == money(Decimal(36_000 + 90_000)))
        #expect(figure(.target, in: card) == totals.targets(of: [trip, car], convert: convert).map { money($0) })
        #expect(figure(.needPerMonth, in: card) == totals.needPerMonth([(goal: trip, need: need), (goal: car, need: nil)], convert: convert).map { money($0) })
        #expect(card?.items == [.goal(trip.id), .goal(car.id)])
        
        let detail = show(ShowTool().run(op(.goals, ref: 1), maps: ContextMaps(goals: [1: trip.id]), snapshot: snapshot))
        #expect(figure(.left, in: detail) == money(600, "USD"))
        #expect(figure(.needPerMonth, in: detail) == need.map { money($0, "USD") })
        #expect(figure(.status, in: detail) == .text("saving"))
        #expect(detail?.items == [.goalMove(moves[0].id)])
    }
    
    @Test func debtsEqualDebtTotals() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "USD", dueDate: Fixture.day("2027-02-28"))
        let friend = Debt(name: "Friend", amount: 5_000, currencyCode: "RUB")
        let paid = DebtPayment(debtID: loan.id, amount: 400, currencyCode: "USD", day: Fixture.day("2026-12-01"))
        let snapshot = AssistantSnapshot.reading(debts: [friend, loan], debtPayments: [loan.id: [paid]])
        let card = show(ShowTool().run(op(.debts), maps: ContextMaps(), snapshot: snapshot))
        let calculator = DebtCalculator(calendar: Fixture.calendar)
        let totals = DebtTotals()
        let need = calculator.monthlyNeed(of: loan, repaid: 400, today: today)
        
        #expect(figure(.left, in: card) == money(totals.left([(debt: loan, left: 600), (debt: friend, left: 5_000)], convert: convert).amount))
        #expect(figure(.needPerMonth, in: card) == totals.needPerMonth([(debt: loan, need: need)], convert: convert).map { money($0) })
        #expect(card?.items == [.debt(loan.id), .debt(friend.id)])
        #expect(card?.query.debtKind == .borrowed)
        
        let detail = show(ShowTool().run(op(.debts, ref: 1), maps: ContextMaps(debts: [1: loan.id]), snapshot: snapshot))
        #expect(figure(.repaid, in: detail) == money(400, "USD"))
        #expect(figure(.left, in: detail) == money(600, "USD"))
        #expect(figure(.status, in: detail) == .text("repaying"))
        #expect(detail?.items == [.repayment(paid.id)])
    }
    
    @Test func eachSideOfTheDebtsIsACardOfItsOwn() {
        let due = Fixture.day("2027-02-28")
        let loan = Debt(name: "Loan", category: .carLoan, amount: 1_000, currencyCode: "RUB", dueDate: due)
        let friend = Debt(name: "Friend", kind: .lent, category: .personal, amount: 5_000, currencyCode: "RUB", dueDate: due)
        let abroad = Debt(name: "Abroad", kind: .lent, category: .work, amount: 10, currencyCode: "XYZ")
        let paid = DebtPayment(debtID: friend.id, amount: 1_000, currencyCode: "RUB", day: Fixture.day("2026-12-01"))
        let snapshot = AssistantSnapshot.reading(debts: [abroad, friend, loan], debtPayments: [friend.id: [paid]])
        let both = ShowTool().run(op(.debts), maps: ContextMaps(), snapshot: snapshot)
        let lent = ShowTool().run(AssistantOp(kind: .show, type: "debts", direction: .lent), maps: ContextMaps(), snapshot: snapshot)
        let cards = shows(both)
        
        #expect(cards.map(\.query.debtKind) == [.borrowed, .lent])
        #expect(cards.map(\.items) == [[.debt(loan.id)], [.debt(friend.id), .debt(abroad.id)]])
        #expect(cards.map { figure(.left, in: $0) } == [money(1_000), money(4_000)])
        #expect(cards.map { figure(.count, in: $0) } == [.count(1), .count(2)])
        #expect(cards.map { figure(.needPerMonth, in: $0) } == [money(500), nil])
        #expect(cards.map { figure(.noRate, in: $0) } == [nil, .count(1)])
        #expect(both.section?.opLine == "show debts: rows: borrowed first, then lent; each as its screen orders them: overdue first, then by due date")
        #expect(both.section?.rows.map(\.codes) == [["debt", "borrowed", "carLoan"], ["debt", "lent", "personal"], ["debt", "lent", "work"]])
        #expect(both.section?.facts.filter { $0.row == nil } == [
            ResultFact(label: "owed by the user in total", value: money(1_000)),
            ResultFact(label: "owed to the user in total", value: money(4_000)),
            ResultFact(label: "need a month in total, debts the user owes", value: money(500)),
            ResultFact(label: "active borrowed debts", value: .count(1)),
            ResultFact(label: "active lent debts", value: .count(2)),
            ResultFact(label: "debts without a rate, left out of the total owed to the user", value: .count(1))
        ])
        
        #expect(shows(lent) == [cards[1]])
        #expect(lent.section?.opLine == "show debts: rows as their screen orders them: overdue first, then by due date")
        #expect(lent.section?.rows.map(\.name) == ["Friend", "Abroad"])
    }
    
    @Test func aNamedDebtWinsOverTheAskedSide() {
        let loan = Debt(name: "Loan", category: .carLoan, amount: 1_000, currencyCode: "RUB")
        let friend = Debt(name: "Friend", kind: .lent, category: .personal, amount: 5_000, currencyCode: "RUB")
        let snapshot = AssistantSnapshot.reading(debts: [loan, friend])
        let output = ShowTool().run(
            AssistantOp(kind: .show, type: "debts", ref: 1, direction: .lent),
            maps: ContextMaps(debts: [1: loan.id, 2: friend.id]),
            snapshot: snapshot
        )
        
        #expect(shows(output).map(\.target) == [.debt(loan.id)])
        #expect(shows(output).map(\.query.debtKind) == [nil])
        #expect(output.section?.rows == [ResultRow(name: "Loan", codes: ["debt", "borrowed", "carLoan"])])
    }
    
    @Test func debtsThatAreNotThereAreOneEmptyCard() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let run: (MoveDirection?, [Debt]) -> ToolOutput = { direction, debts in
            ShowTool().run(AssistantOp(kind: .show, type: "debts", direction: direction), maps: ContextMaps(), snapshot: .reading(debts: debts))
        }
        let none = run(nil, [])
        let lent = run(.lent, [loan])
        
        #expect(shows(none).map(\.query.debtKind) == [nil])
        #expect(shows(lent).map(\.query.debtKind) == [.lent])
        for output in [none, lent] {
            #expect(output.isEmpty)
            #expect(shows(output).allSatisfy { $0.items.isEmpty && !$0.figures.isEmpty })
        }
        #expect(run(nil, [loan]).cards.count == 1)
    }
    
    @Test func closedGoalsAndDebtsFollowTheOpenOnesLatestFirst() {
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let phone = Goal(name: "Phone", currencyCode: "RUB", completedAt: Fixture.day("2026-10-01"))
        let bike = Goal(name: "Bike", currencyCode: "RUB", completedAt: Fixture.day("2026-11-20"))
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let credit = Debt(name: "Card", amount: 500, currencyCode: "RUB")
        let friend = Debt(name: "Friend", amount: 500, currencyCode: "RUB")
        let repaid: (Debt, String) -> [DebtPayment] = { debt, day in
            [DebtPayment(debtID: debt.id, amount: debt.amount, currencyCode: "RUB", day: Fixture.day(day))]
        }
        let snapshot = AssistantSnapshot.reading(
            goals: [phone, trip, bike],
            debts: [credit, loan, friend],
            debtPayments: [credit.id: repaid(credit, "2026-09-01"), friend.id: repaid(friend, "2026-12-01")]
        )
        
        #expect(show(ShowTool().run(op(.goals), maps: ContextMaps(), snapshot: snapshot))?.items == [.goal(trip.id), .goal(bike.id), .goal(phone.id)])
        #expect(show(ShowTool().run(op(.debts), maps: ContextMaps(), snapshot: snapshot))?.items == [.debt(loan.id), .debt(friend.id), .debt(credit.id)])
        #expect(snapshot.openDebts == [loan])
    }
    
    @Test func assetsAndLedgerEqualTheirCalculators() {
        let flatAsset = Asset(name: "Flat", amount: 100_000, currencyCode: "USD", category: .realEstate)
        let car = Asset(name: "Car", amount: 2_000_000, currencyCode: "RUB", category: .vehicles)
        let box = Asset(name: "Box", currencyCode: "RUB", category: .other)
        let rentEntry = Fixture.entry(.income, 500, on: "2026-12-05", category: .rent, code: "USD", assetID: flatAsset.id)
        let repair = Fixture.entry(.expense, 200, on: "2026-12-07", category: .repairs, code: "USD", assetID: flatAsset.id)
        let old = Fixture.entry(.expense, 50, on: "2026-11-07", category: .repairs, code: "USD", assetID: flatAsset.id)
        let snapshot = AssistantSnapshot.reading(assets: [box, car, flatAsset], entries: [flatAsset.id: [repair, rentEntry, old]])
        let card = show(ShowTool().run(op(.assets), maps: ContextMaps(), snapshot: snapshot))
        let calculator = AssetCalculator()
        
        #expect(figure(.value, in: card) == money(calculator.summary(of: [box, car, flatAsset], convert: convert).amount))
        #expect(card?.items == calculator.sorted([box, car, flatAsset], convert: convert).map { TargetRef.asset($0.id) })
        #expect(card?.items == [.asset(flatAsset.id), .asset(car.id), .asset(box.id)])
        
        let detail = show(ShowTool().run(op(.assets, ref: 1), maps: ContextMaps(assets: [1: flatAsset.id]), snapshot: snapshot))
        let ledger = AssetLedgerCalculator(calendar: Fixture.calendar).summary(of: [repair, rentEntry, old], code: "USD") { Fixture.exchange($0, $1, $2) }
        #expect(figure(.income, in: detail) == money(ledger.income, "USD"))
        #expect(figure(.expense, in: detail) == money(ledger.expense, "USD"))
        #expect(figure(.net, in: detail) == money(250, "USD"))
        #expect(detail?.query == ShowQuery())
        #expect(detail?.items == [.ledgerEntry(repair.id), .ledgerEntry(rentEntry.id), .ledgerEntry(old.id)])
    }
    
    @Test func balanceEqualsTheBalanceState() {
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9))
        let correction = BalanceRecord(amount: 48_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9))
        let movement = BalanceMovement(spent: 1_700, received: 1_200)
        let state = BalanceState(baseCode: "RUB", summary: BalanceSummary(amount: 47_500, excludedCount: 0), widget: nil, movement: movement)
        let on = AssistantSnapshot.reading(balanceRecords: [start, correction], balance: state, isBalanceOn: true)
        let output = ShowTool().run(op(.balance), maps: ContextMaps(), snapshot: on)
        let card = show(output)
        let facts = Dictionary(output.section?.facts.map { ($0.label, $0.value) } ?? []) { first, _ in first }
        let off = show(ShowTool().run(op(.balance), maps: ContextMaps(), snapshot: .reading(balanceRecords: [start], balance: state)))
        
        #expect(figure(.balance, in: card) == money(47_500))
        #expect(figure(.lastCorrection, in: card) == .day("2026-12-10"))
        #expect(facts["balance below the last correction by"] == money(500))
        #expect(facts["spent since the last correction, subscriptions and bills included"] == money(1_700))
        #expect(facts["received since the last correction"] == money(1_200))
        #expect(card?.items == [.balanceRecord(correction.id), .balanceRecord(start.id)])
        #expect(card?.isBalanceOff == false)
        #expect(off?.isBalanceOff == true)
        #expect(off?.figures.isEmpty == true)
        #expect(ShowTool().run(op(.balance), maps: ContextMaps(), snapshot: .reading(isBalanceOn: true)).isEmpty)
    }
    
    @Test func onlyMoneyLentIsNotANetWorthOfNothing() {
        let friend = Debt(name: "Friend", kind: .lent, category: .personal, amount: 5_000, currencyCode: "RUB")
        let paid = { (amount: Decimal) in DebtPayment(debtID: friend.id, amount: amount, currencyCode: "RUB", day: Fixture.day("2026-12-01")) }
        let output = ShowTool().run(op(.worth), maps: ContextMaps(), snapshot: .reading(debts: [friend], debtPayments: [friend.id: [paid(1_000)]]))
        let repaid = ShowTool().run(op(.worth), maps: ContextMaps(), snapshot: .reading(debts: [friend], debtPayments: [friend.id: [paid(5_000)]]))
        
        #expect(!output.isEmpty)
        #expect(show(output)?.figures == [CardFigure(key: .balanceState, value: .text("off")), CardFigure(key: .lent, value: money(4_000))])
        #expect(output.section?.facts == [
            ResultFact(label: "balance", value: .text("off")),
            ResultFact(label: "owed to the user in total", value: money(4_000))
        ])
        #expect(repaid.isEmpty)
    }
    
    @Test func aMonthBeforeTheFirstRecordIsItsOwnEmptyReview() {
        let run = { (month: String) in ReviewTool().run(AssistantOp(kind: .review, month: month), maps: ContextMaps(), snapshot: snapshot) }
        let early = run("2025-05")
        
        #expect(early.isEmpty)
        #expect(early.cards == [.review(ReviewCard(month: "2025-05", day: "2026-12-15", baseCode: Usage.baseCode))])
        #expect(early.section?.facts == [ResultFact(label: "month", value: .month("2025-05"))])
        #expect(!run("").isEmpty)
        #expect(run("").section?.facts.first == ResultFact(label: "month", value: .month("2026-11")))
    }
    
    @Test func listsCarryCategoriesSettingsAndImports() {
        let record = ImportRecord(spendIDs: [UUID(), UUID()], incomeIDs: [], paymentIDs: [UUID()], id: UUID(), date: Fixture.day("2026-12-01"), files: ["bank.pdf"])
        let snapshot = AssistantSnapshot.reading(name: "Анна", categories: categories, categoryNames: names, imports: [record])
        let spending = show(ShowTool().run(AssistantOp(kind: .show, type: "categories", kinds: [.spending]), maps: ContextMaps(), snapshot: snapshot))
        let settings = ShowTool().run(op(.settings), maps: ContextMaps(), snapshot: snapshot)
        let imports = ShowTool().run(op(.imports), maps: ContextMaps(), snapshot: snapshot)
        
        #expect(spending?.items == [.category(food), .category(taxi)])
        #expect(settings.section?.opLine.contains("main currency RUB; entry currency as main; balance off; theme dark") == true)
        #expect(settings.section?.rows == [ResultRow(name: "Анна", codes: ["name"])])
        #expect(settings.section?.facts == [ResultFact(label: "background intensity", value: .percent(60))])
        #expect(imports.section?.rows == [ResultRow(name: "bank.pdf", codes: ["import"])])
        #expect(imports.section?.facts.last == ResultFact(row: 0, label: "records", value: .count(3)))
        #expect(ShowTool().run(op(.imports), maps: ContextMaps(), snapshot: .reading()).isEmpty)
        #expect(ShowTool().run(op(.goals), maps: ContextMaps(), snapshot: .reading()).isEmpty)
    }
}
