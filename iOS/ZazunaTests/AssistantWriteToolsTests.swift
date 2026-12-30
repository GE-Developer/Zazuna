//
//  AssistantWriteToolsTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantWriteToolsTests {
    private let today = Fixture.moment("2026-12-15", 15)
    private let emptyMaps = ContextMaps()
    
    // MARK: - Selectors
    
    @Test func aJournalSelectorFindsNoneOneOrAChooserInTheJournalOrder() throws {
        let late = spend("Taxi", 300, on: "2026-12-14", at: 18)
        let early = spend("Taxi", 500, on: "2026-12-14", at: 9)
        let coffee = spend("Coffee", 5, on: "2026-12-14", at: 12)
        let older = spend("taxi home", 200, on: "2026-12-10", at: 9)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [older, coffee, early, late])
        
        let chooser = try #require(deletion(AssistantOp(kind: .delete, type: "spend", words: ["TAXI"]), snapshot: snapshot))
        #expect(chooser.rows.map(\.ref) == [.spend(late.id), .spend(early.id), .spend(older.id)])
        #expect(!chooser.isBulk)
        #expect(!chooser.isNarrowed)
        
        #expect(deletion(AssistantOp(kind: .delete, type: "spend", words: ["taxi"], date: "2026-12-10"), snapshot: snapshot)?.rows.map(\.ref) == [.spend(older.id)])
        #expect(deletion(AssistantOp(kind: .delete, type: "spend", words: ["taxi"], amount: "500"), snapshot: snapshot)?.rows.map(\.ref) == [.spend(early.id)])
        #expect(deletion(AssistantOp(kind: .delete, type: "spend", minAmount: "250"), snapshot: snapshot)?.rows.map(\.ref) == [.spend(late.id), .spend(early.id)])
        
        let nothing = try #require(deletion(AssistantOp(kind: .delete, type: "spend", words: ["pizza"]), snapshot: snapshot))
        #expect(nothing.rows.isEmpty)
        #expect(nothing.query == SearchQuery(intent: .find, kinds: [.spending], words: ["pizza"], preset: .allTime))
    }
    
    @Test func incomesComeFromTheOneTimeJournalOnly() {
        let salary = Fixture.plan()
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-14", plan: salary, planDay: "2026-12-05", planAmount: 90_000)
        let bonus = Fixture.record(.income, 1_000, on: "2026-12-10", note: "Bonus")
        let snapshot = AssistantSnapshot.reading(today: today, plans: [salary], incomes: [receipt, bonus])
        
        #expect(deletion(AssistantOp(kind: .delete, type: "income", pick: .newest), snapshot: snapshot)?.rows.map(\.ref) == [.income(bonus.id)])
        #expect(deletion(AssistantOp(kind: .delete, type: "income"), snapshot: snapshot)?.rows.map(\.ref) == [.income(bonus.id)])
    }
    
    @Test func overTwentyShowsTheFirstTwentyWithoutABulkButton() throws {
        let spends = (1...25).map { spend("Taxi", Decimal($0), on: String(format: "2026-11-%02d", $0), at: 9) }
        let snapshot = AssistantSnapshot.reading(today: today, spends: spends)
        let narrowed = try #require(deletion(AssistantOp(kind: .delete, type: "spend", all: true, words: ["taxi"]), snapshot: snapshot))
        
        #expect(narrowed.rows.count == 20)
        #expect(narrowed.rows.first?.ref == .spend(spends[24].id))
        #expect(narrowed.rows.last?.ref == .spend(spends[5].id))
        #expect(narrowed.isNarrowed)
        #expect(!narrowed.isBulk)
        #expect(narrowed.isEvery == true)
        #expect(narrowed.total == 25)
        
        let few = AssistantSnapshot.reading(today: today, spends: Array(spends.prefix(5)))
        let all = try #require(deletion(AssistantOp(kind: .delete, type: "spend", all: true, words: ["taxi"]), snapshot: few))
        #expect(all.rows.count == 5)
        #expect(all.isBulk)
        #expect(all.total == nil)
        #expect(deletion(AssistantOp(kind: .delete, type: "spend", words: ["taxi"]), snapshot: few)?.isBulk == false)
        
        for (count, isBulk) in [(20, true), (21, false)] {
            let some = AssistantSnapshot.reading(today: today, spends: Array(spends.prefix(count)))
            #expect(deletion(AssistantOp(kind: .delete, type: "spend", all: true), snapshot: some)?.isBulk == isBulk)
        }
    }
    
    @Test func bulkIsOnlyForTheKindsThatAllowIt() {
        let payments = [Fixture.payment(name: "Netflix"), Fixture.payment(name: "Spotify", amount: 50)]
        let plans = [Fixture.plan("Salary", paused: "2026-11-01"), Fixture.plan("Rent", paused: "2026-11-01")]
        let goals = [Goal(name: "Trip", currencyCode: "RUB"), Goal(name: "Car", currencyCode: "RUB")]
        let spends = [spend("Coffee", 5, on: "2026-12-14", at: 9), spend("Coffee", 6, on: "2026-12-13", at: 9)]
        let snapshot = AssistantSnapshot.reading(today: today, payments: payments, plans: plans, goals: goals, spends: spends)
        
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause, all: true), snapshot: snapshot)?.isBulk == true)
        #expect(action(AssistantOp(kind: .act, type: "regular_income", action: .resume, all: true), snapshot: snapshot)?.isBulk == true)
        #expect(deletion(AssistantOp(kind: .delete, type: "subscription", all: true), snapshot: snapshot)?.isBulk == true)
        #expect(deletion(AssistantOp(kind: .delete, type: "regular_income", all: true), snapshot: snapshot)?.isBulk == false)
        #expect(deletion(AssistantOp(kind: .delete, type: "goal", all: true), snapshot: snapshot)?.isBulk == false)
        #expect(action(AssistantOp(kind: .act, type: "goal", action: .complete, all: true), snapshot: snapshot)?.isBulk == false)
        #expect(action(AssistantOp(kind: .act, type: "spend", action: .repeatToday, all: true, words: ["coffee"]), snapshot: snapshot)?.isBulk == false)
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause), snapshot: snapshot)?.isBulk == false)
    }
    
    @Test func theCardRemembersThatEveryOneWasAskedFor() {
        let goals = [Goal(name: "Trip", currencyCode: "RUB"), Goal(name: "Car", currencyCode: "RUB")]
        let payments = [Fixture.payment(name: "Netflix"), Fixture.payment(name: "Spotify")]
        let spends = [spend("Coffee", 5, on: "2026-12-14", at: 9), spend("Coffee", 6, on: "2026-12-13", at: 9)]
        let maps = ContextMaps(payments: [1: payments[0].id, 2: payments[1].id], goals: [1: goals[0].id, 2: goals[1].id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: payments, goals: goals, spends: spends)
        let clearing = AssistantOp(kind: .edit, type: "spend", all: true, words: ["coffee"], clear: [.category])
        
        #expect(deletion(AssistantOp(kind: .delete, type: "goal", refs: [1, 2], all: true), maps: maps, snapshot: snapshot)?.isEvery == true)
        #expect(deletion(AssistantOp(kind: .delete, type: "goal", refs: [1, 2]), maps: maps, snapshot: snapshot)?.isEvery == nil)
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause, refs: [1, 2], all: true), maps: maps, snapshot: snapshot)?.isEvery == true)
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause, refs: [1, 2]), maps: maps, snapshot: snapshot)?.isEvery == false)
        guard case .action(let change)? = EditTool().run(clearing, maps: maps, snapshot: snapshot).cards.first else { Issue.record("no bulk card"); return }
        #expect(change.isEvery)
    }
    
    @Test func namedItemsFollowTheirNumbersAndKind() {
        let netflix = Fixture.payment(name: "Netflix")
        let rent = Fixture.payment(name: "Rent", kind: .expense)
        let maps = ContextMaps(payments: [1: netflix.id, 2: rent.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix, rent])
        
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause, ref: 1), maps: maps, snapshot: snapshot)?.rows.map(\.ref) == [.payment(netflix.id)])
        #expect(action(AssistantOp(kind: .act, type: "subscription", action: .pause, ref: 2), maps: maps, snapshot: snapshot)?.rows.isEmpty == true)
        #expect(action(AssistantOp(kind: .act, type: "bill", action: .pause, refs: [1, 2]), maps: maps, snapshot: snapshot)?.rows.map(\.ref) == [.payment(rent.id)])
    }
    
    @Test func writeSelectorsMatchWordsLikeTheSearchDoes() {
        let chance = spend("Случайная покупка", 10, on: "2026-12-14", at: 9)
        let tea = spend("Чай зелёный", 11, on: "2026-12-14", at: 10)
        let cafe = spend("Кофейня", 12, on: "2026-12-13", at: 9)
        let takeaway = spend("Кофе с собой", 13, on: "2026-12-12", at: 9)
        let netflix = Fixture.payment(name: "Netflix")
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix], spends: [chance, tea, cafe, takeaway])
        let found: ([String]) -> [TargetRef] = { words in
            deletion(AssistantOp(kind: .delete, type: "spend", words: words), snapshot: snapshot)?.rows.map(\.ref) ?? []
        }
        let paused: ([String]) -> [TargetRef] = { words in
            action(AssistantOp(kind: .act, type: "subscription", action: .pause, words: words), snapshot: snapshot)?.rows.map(\.ref) ?? []
        }
        
        #expect(found(["чай"]) == [.spend(tea.id)])
        #expect(found(["кофе"]) == [.spend(cafe.id), .spend(takeaway.id)])
        #expect(found(["КОФЕ С"]) == [.spend(takeaway.id)])
        #expect(paused(["flix"]).isEmpty)
        #expect(paused(["net"]).isEmpty)
        #expect(paused(["netf"]) == [.payment(netflix.id)])
    }
    
    @Test func aDeleteFindsWhatTheSearchBeforeItShowed() {
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let home = PaymentCategory(kind: .expense, sortOrder: 0)
        let market = Spend(amount: 300, currencyCode: "RUB", day: Fixture.day("2026-12-10"), categoryID: food.id, note: "Market")
        let bread = Spend(amount: 40, currencyCode: "RUB", day: Fixture.day("2026-12-11"), categoryID: food.id)
        let gas = spend("Gas", 900, on: "2026-12-12", at: 9)
        let gasket = spend("Gasket", 50, on: "2026-12-12", at: 10)
        var heating = Fixture.payment(name: "Power", kind: .expense, first: "2026-01-10")
        heating.purpose = "Heating"
        heating.categoryID = home.id
        let snapshot = AssistantSnapshot.reading(
            today: today,
            categories: [food, home],
            categoryNames: [food.id: "Groceries", home.id: "Utilities"],
            payments: [heating],
            spends: [market, bread, gas, gasket]
        )
        let engine = SearchEngine(calendar: Fixture.calendar, today: today)
        let refs: (String, String) -> Set<TargetRef> = { type, word in
            Set(deletion(AssistantOp(kind: .delete, type: type, words: [word]), snapshot: snapshot)?.rows.map(\.ref) ?? [])
        }
        let shown: (CategoryKind, String) -> Set<UUID> = { kind, word in
            Set(engine.run(SearchQuery(kinds: [kind], words: [word], preset: .allTime), data: SearchData(snapshot)).main.records.map(\.recordID))
        }
        
        #expect(refs("spend", "grocer") == [.spend(market.id), .spend(bread.id)])
        #expect(refs("spend", "gas") == [.spend(gas.id)])
        #expect(refs("spend", "gask") == [.spend(gasket.id)])
        #expect(refs("bill", "heating") == [.payment(heating.id)])
        #expect(refs("bill", "utilities") == [.payment(heating.id)])
        for word in ["grocer", "gas", "gask", "market", "power", "bread"] {
            #expect(refs("spend", word) == Set(shown(.spending, word).map { .spend($0) }), "\(word)")
        }
        for word in ["power", "heating", "utilit", "heat", "gas"] {
            #expect(refs("bill", word) == Set(shown(.expense, word).map { .payment($0) }), "\(word)")
        }
    }
    
    @Test func wordsOfScriptsWithoutSpacesMatchInsideANote() {
        let coffee = spend("スタバでコーヒーを買った", 10, on: "2026-12-14", at: 9)
        let latte = spend("在星巴克买咖啡和蛋糕", 11, on: "2026-12-14", at: 10)
        let taxi = spend("ค่าแท็กซี่ไปสนามบิน", 12, on: "2026-12-13", at: 9)
        let amazon = spend("在Amazon购买", 13, on: "2026-12-12", at: 9)
        let chance = spend("Случайная покупка", 14, on: "2026-12-11", at: 9)
        let tea = spend("Чай зелёный", 15, on: "2026-12-10", at: 9)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [coffee, latte, taxi, amazon, chance, tea])
        let found: ([String]) -> [TargetRef] = { words in
            deletion(AssistantOp(kind: .delete, type: "spend", words: words), snapshot: snapshot)?.rows.map(\.ref) ?? []
        }
        
        #expect(found(["コーヒー", "coffee"]) == [.spend(coffee.id)])
        #expect(found(["咖啡"]) == [.spend(latte.id)])
        #expect(found(["แท็กซี่"]) == [.spend(taxi.id)])
        #expect(found(["amazon"]) == [.spend(amazon.id)])
        #expect(found(["mazon"]).isEmpty)
        #expect(found(["чай"]) == [.spend(tea.id)])
    }
    
    @Test func aSideNarrowsDebtsAndRepaymentsWithoutANumber() {
        let loan = Debt(name: "Loan", amount: 5_000, currencyCode: "RUB")
        let anna = Debt(name: "Анна", kind: .lent, amount: 300, currencyCode: "RUB")
        let ivan = Debt(name: "Иван", kind: .lent, amount: 200, currencyCode: "RUB")
        let payments = [loan, anna, ivan].map { DebtPayment(debtID: $0.id, amount: $0.amount / 2, currencyCode: "RUB", day: Fixture.day("2026-12-10")) }
        let maps = ContextMaps(debts: [1: loan.id, 2: anna.id, 3: ivan.id])
        let snapshot = AssistantSnapshot.reading(today: today, debts: [loan, anna, ivan], debtPayments: Dictionary(grouping: payments, by: \.debtID))
        let refs: (AssistantOp) -> Set<TargetRef> = { op in Set(deletion(op, maps: maps, snapshot: snapshot)?.rows.map(\.ref) ?? []) }
        
        #expect(refs(AssistantOp(kind: .delete, type: "debt", pick: .largest, direction: .lent)) == [.debt(anna.id)])
        #expect(refs(AssistantOp(kind: .delete, type: "debt", all: true, direction: .lent)) == [.debt(anna.id), .debt(ivan.id)])
        #expect(refs(AssistantOp(kind: .delete, type: "debt", ref: 1, direction: .lent)) == [.debt(loan.id)])
        #expect(refs(AssistantOp(kind: .delete, type: "repayment", pick: .largest, direction: .lent)) == [.repayment(payments[1].id)])
        #expect(refs(AssistantOp(kind: .delete, type: "repayment", all: true, direction: .borrowed)) == [.repayment(payments[0].id)])
        #expect(refs(AssistantOp(kind: .delete, type: "repayment", refs: [1, 3], direction: .lent)) == [.repayment(payments[0].id), .repayment(payments[2].id)])
    }
    
    // MARK: - Pick
    
    @Test func pickTakesTheFirstRowOfTheScreensSort() {
        let netflix = Fixture.payment(name: "Netflix", amount: 20, first: "2026-01-05")
        let spotify = Fixture.payment(name: "Spotify", amount: 10, first: "2026-03-01")
        let disney = Fixture.payment(name: "Disney", amount: 30, cycle: .yearly, first: "2025-06-01")
        let ended = Fixture.payment(name: "Old", amount: 1, first: "2025-01-01", last: "2026-06-01")
        var gym = Fixture.payment(name: "Gym", amount: 100, first: "2026-02-10")
        gym.isArchived = true
        gym.pauses = [PausePeriod(start: Fixture.day("2026-11-01"))]
        let snapshot = AssistantSnapshot.reading(today: today, payments: [gym, ended, disney, spotify, netflix])
        let picked: (ActKind?, PickKind) -> TargetRef? = { act, pick in
            let op = AssistantOp(kind: act == nil ? .delete : .act, type: "subscription", action: act, pick: pick)
            return act == nil ? deletion(op, snapshot: snapshot)?.rows.first?.ref : action(op, snapshot: snapshot)?.rows.first?.ref
        }
        
        #expect(picked(nil, .largest) == .payment(netflix.id))
        #expect(picked(nil, .smallest) == .payment(disney.id))
        #expect(picked(nil, .oldest) == .payment(disney.id))
        #expect(picked(nil, .newest) == .payment(spotify.id))
        #expect(picked(.pause, .largest) == .payment(netflix.id))
        #expect(picked(.resume, .largest) == .payment(gym.id))
    }
    
    @Test func pickUsesEachListsOwnOrder() {
        let small = spend("Lunch", 100, on: "2026-12-10", at: 9)
        let dollars = Spend(amount: 50, currencyCode: "USD", day: Fixture.day("2026-12-12"), note: "Book", createdAt: Fixture.moment("2026-12-12", 9))
        let latest = spend("Dinner", 300, on: "2026-12-14", at: 9)
        let flat = Asset(name: "Flat", amount: 100_000, currencyCode: "RUB", createdAt: Fixture.moment("2026-01-01", 9))
        let car = Asset(name: "Car", amount: 2_000, currencyCode: "USD", createdAt: Fixture.moment("2026-02-01", 9))
        let box = Asset(name: "Box", currencyCode: "RUB", createdAt: Fixture.moment("2026-03-01", 9))
        let trip = Goal(name: "Trip", currencyCode: "EUR", target: 2_000)
        let house = Goal(name: "House", currencyCode: "RUB", target: 150_000)
        let done = Goal(name: "Laptop", currencyCode: "RUB", target: 1_000_000, completedAt: Fixture.day("2026-10-01"))
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let mortgage = Debt(name: "Mortgage", amount: 5_000, currencyCode: "RUB")
        let start = BalanceRecord(amount: 1_000, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9), calendar: Fixture.calendar)
        let correction = BalanceRecord(amount: 2_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        let snapshot = AssistantSnapshot.reading(
            today: today,
            goals: [trip, house, done],
            debts: [loan, mortgage],
            debtPayments: [loan.id: [DebtPayment(debtID: loan.id, amount: 200, currencyCode: "RUB")]],
            assets: [flat, car, box],
            balanceRecords: [start, correction],
            spends: [small, dollars, latest]
        )
        let first: (String, PickKind) -> TargetRef? = { type, pick in
            deletion(AssistantOp(kind: .delete, type: type, pick: pick), snapshot: snapshot)?.rows.first?.ref
        }
        
        #expect(first("spend", .largest) == .spend(dollars.id))
        #expect(first("spend", .smallest) == .spend(small.id))
        #expect(first("spend", .newest) == .spend(latest.id))
        #expect(first("spend", .oldest) == .spend(small.id))
        #expect(first("asset", .largest) == .asset(car.id))
        #expect(first("asset", .smallest) == .asset(flat.id))
        #expect(first("asset", .newest) == .asset(box.id))
        #expect(first("goal", .largest) == .goal(trip.id))
        #expect(first("goal", .smallest) == .goal(house.id))
        #expect(first("debt", .largest) == .debt(mortgage.id))
        #expect(first("debt", .smallest) == .debt(loan.id))
        #expect(first("balance", .newest) == .balanceRecord(correction.id))
        #expect(first("balance", .oldest) == .balanceRecord(start.id))
        #expect(first("balance", PickKind.none) == .balanceRecord(correction.id))
        #expect(first("balance", .largest) == nil)
        #expect(first("balance", .smallest) == nil)
        
        let alone = AssistantSnapshot.reading(today: today, balanceRecords: [start])
        #expect(deletion(AssistantOp(kind: .delete, type: "balance", pick: .largest), snapshot: alone)?.rows.isEmpty == true)
    }
    
    @Test func childRecordsPickByTheirValueInTheMainCurrency() {
        let trip = Goal(name: "Trip", currencyCode: "RUB")
        let dollars = GoalMove(goalID: trip.id, amount: 100, currencyCode: "USD")
        let rubles = GoalMove(goalID: trip.id, amount: 4_000, currencyCode: "RUB")
        let kept = GoalMove(goalID: trip.id, amount: 50, currencyCode: "EUR", goalAmount: 9_500, goalCode: "RUB")
        let unknown = GoalMove(goalID: trip.id, amount: 1_000_000, currencyCode: "XYZ")
        let loan = Debt(name: "Loan", amount: 100_000, currencyCode: "RUB")
        let car = Debt(name: "Car", amount: 10_000, currencyCode: "USD")
        let rubleRepayment = DebtPayment(debtID: loan.id, amount: 5_000, currencyCode: "RUB")
        let dollarRepayment = DebtPayment(debtID: car.id, amount: 100, currencyCode: "USD")
        let flat = Asset(name: "Flat", currencyCode: "RUB")
        let truck = Asset(name: "Truck", currencyCode: "USD")
        let rent = Fixture.entry(.income, 5_000, assetID: flat.id)
        let fuel = Fixture.entry(.expense, 100, code: "USD", assetID: truck.id)
        let snapshot = AssistantSnapshot.reading(
            today: today,
            goals: [trip],
            moves: [rubles, dollars, kept, unknown],
            debts: [loan, car],
            debtPayments: [loan.id: [rubleRepayment], car.id: [dollarRepayment]],
            assets: [flat, truck],
            entries: [flat.id: [rent], truck.id: [fuel]]
        )
        let first: (String, PickKind) -> TargetRef? = { type, pick in
            deletion(AssistantOp(kind: .delete, type: type, pick: pick), snapshot: snapshot)?.rows.first?.ref
        }
        
        #expect(first("goal_move", .largest) == .goalMove(kept.id))
        #expect(first("goal_move", .smallest) == .goalMove(rubles.id))
        #expect(first("repayment", .largest) == .repayment(dollarRepayment.id))
        #expect(first("repayment", .smallest) == .repayment(rubleRepayment.id))
        #expect(first("ledger_entry", .largest) == .ledgerEntry(fuel.id))
        #expect(first("ledger_entry", .smallest) == .ledgerEntry(rent.id))
    }
    
    // MARK: - Actions
    
    @Test func anItemAlreadyInTheAskedStateHasNoButton() {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        netflix.isArchived = true
        netflix.pauses = [PausePeriod(start: Fixture.day("2026-12-01"))]
        let spotify = Fixture.payment(name: "Spotify", first: "2026-03-01")
        let dueToday = Fixture.payment(name: "Music", first: "2026-01-15")
        let finished = Goal(name: "Trip", currencyCode: "RUB", completedAt: Fixture.day("2026-12-01"))
        let maps = ContextMaps(payments: [1: netflix.id, 2: spotify.id, 3: dueToday.id], goals: [1: finished.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix, spotify, dueToday], goals: [finished])
        let row: (ActKind, String, Int) -> WriteTarget? = { act, type, ref in
            action(AssistantOp(kind: .act, type: type, action: act, ref: ref), maps: maps, snapshot: snapshot)?.rows.first
        }
        
        #expect(row(.pause, "subscription", 1)?.isAlready == true)
        #expect(row(.pause, "subscription", 1)?.effect == nil)
        #expect(row(.pause, "subscription", 2) == WriteTarget(ref: .payment(spotify.id), effect: .day("2026-12-15")))
        #expect(row(.pause, "subscription", 3)?.effect == .day("2026-12-16"))
        #expect(row(.resume, "subscription", 2)?.isAlready == true)
        #expect(row(.resume, "subscription", 1)?.isAlready == false)
        #expect(row(.complete, "goal", 1)?.isAlready == true)
        #expect(row(.reopen, "goal", 1)?.isAlready == false)
    }
    
    @Test func repeatRowsCarryAnIDMadeWithTheCard() throws {
        let coffee = spend("Coffee", 5, on: "2026-12-14", at: 9)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [coffee])
        let op = AssistantOp(kind: .act, type: "spend", action: .repeatToday, words: ["coffee"])
        let first = try #require(action(op, snapshot: snapshot)?.rows.first)
        let second = try #require(action(op, snapshot: snapshot)?.rows.first)
        
        #expect(first.ref == .spend(coffee.id))
        #expect(first.createID != nil)
        #expect(first.createID != second.createID)
        #expect(!first.isAlready)
    }
    
    @Test func chargesAndExpectedIncomesResolveByDay() {
        let netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        var salary = Fixture.plan("Salary")
        salary.skippedDays = ["2026-11-05"]
        let maps = ContextMaps(payments: [1: netflix.id], plans: [1: salary.id])
        let open = AssistantSnapshot.reading(today: today, payments: [netflix], plans: [salary])
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-06", plan: salary, planDay: "2026-12-05", planAmount: 90_000)
        let received = AssistantSnapshot.reading(today: today, payments: [netflix], plans: [salary], incomes: [receipt])
        let rows: (AssistantOp, AssistantSnapshot) -> [WriteTarget] = { op, snapshot in action(op, maps: maps, snapshot: snapshot)?.rows ?? [] }
        
        #expect(rows(AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1), open).map(\.ref) == [.charge(payment: netflix.id, day: "2026-12-05")])
        #expect(rows(AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, date: "2026-11-05"), open).map(\.ref) == [.charge(payment: netflix.id, day: "2026-11-05")])
        #expect(rows(AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, date: "2026-11-06"), open).map(\.ref) == [.charge(payment: netflix.id, day: "2026-11-05")])
        #expect(rows(AssistantOp(kind: .act, type: "regular_income", action: .receive, ref: 1), open) == [WriteTarget(ref: .expected(plan: salary.id, day: "2026-12-05"))])
        #expect(rows(AssistantOp(kind: .act, type: "regular_income", action: .receive, ref: 1), received) == [WriteTarget(ref: .expected(plan: salary.id, day: "2026-12-05"), isAlready: true)])
        #expect(rows(AssistantOp(kind: .act, type: "regular_income", action: .skip, ref: 1, date: "2026-12-05"), received).first?.isAlready == true)
        #expect(rows(AssistantOp(kind: .act, type: "regular_income", action: .unskip, ref: 1), open) == [WriteTarget(ref: .expected(plan: salary.id, day: "2026-11-05"))])
        #expect(rows(AssistantOp(kind: .act, type: "regular_income", action: .unskip, ref: 1, date: "2026-12-05"), open).first?.isAlready == true)
    }
    
    @Test func aNamedDayFindsTheNearestPlannedOne() {
        let salary = Fixture.plan("Salary", first: "2026-10-10")
        var skipped = salary
        skipped.skippedDays = ["2026-12-10"]
        let weekly = Fixture.plan("Shift", cycle: .weekly, first: "2026-10-05", paused: "2026-11-23")
        let netflix = Fixture.payment(name: "Netflix", first: "2026-01-20")
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-10", plan: salary, planDay: "2026-12-10", planAmount: 90_000)
        let maps = ContextMaps(payments: [1: netflix.id], plans: [1: salary.id, 2: weekly.id])
        let card: (ActKind, Int, String, IncomePlan, [Spend]) -> ActionCard? = { act, ref, date, plan, incomes in
            let op = AssistantOp(kind: .act, type: "regular_income", action: act, ref: ref, date: date)
            return action(op, maps: maps, snapshot: .reading(today: today, plans: [plan, weekly], incomes: incomes))
        }
        let december = TargetRef.expected(plan: salary.id, day: "2026-12-10")
        let paid: (String) -> [TargetRef]? = { date in
            let op = AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, date: date)
            return action(op, maps: maps, snapshot: .reading(today: today, payments: [netflix]))?.rows.map(\.ref)
        }
        
        #expect(card(.receive, 1, "2026-12-12", salary, [])?.rows == [WriteTarget(ref: december)])
        #expect(card(.receive, 1, "2026-12-12", salary, [])?.day == "2026-12-12")
        #expect(card(.receive, 1, "", salary, [])?.day == nil)
        #expect(card(.receive, 1, "2026-12-12", salary, [receipt])?.rows == [WriteTarget(ref: december, isAlready: true)])
        #expect(card(.receive, 1, "2026-12-20", salary, [])?.rows.map(\.ref) == [december])
        #expect(card(.receive, 2, "2026-12-07", salary, [])?.rows.isEmpty == true)
        #expect(card(.receive, 2, "2026-11-18", salary, [])?.rows.map(\.ref) == [.expected(plan: weekly.id, day: "2026-11-16")])
        #expect(card(.skip, 1, "2026-12-11", salary, [])?.rows == [WriteTarget(ref: december)])
        #expect(card(.skip, 1, "2026-12-11", skipped, [])?.rows == [WriteTarget(ref: december, isAlready: true)])
        #expect(card(.unskip, 1, "2026-12-11", skipped, [])?.rows == [WriteTarget(ref: december)])
        #expect(card(.skip, 1, "2026-12-11", salary, [])?.day == nil)
        #expect(paid("2026-12-10") == [.charge(payment: netflix.id, day: "2026-11-20")])
        #expect(paid("2026-12-18") == [.charge(payment: netflix.id, day: "2026-11-20")])
    }
    
    @Test func moneyWithoutItsPlanOrBillIsOfferedAsAPlainRecord() throws {
        let snapshot = AssistantSnapshot.reading(today: today)
        let output: (ActKind, String, String) -> ToolOutput = { act, type, amount in
            let op = AssistantOp(kind: .act, type: type, action: act, words: ["salary", "wage"], date: "2026-12-12", amount: amount, currency: "USD")
            return ActTool().run(op, maps: emptyMaps, snapshot: snapshot)
        }
        let draft: (ActKind, String) throws -> DraftPayload = { act, type in
            guard case .drafts(let card)? = output(act, type, "1500").cards.first else { throw CancellationError() }
            return try #require(card.drafts.first)
        }
        let income = try draft(.receive, "regular_income")
        let expense = try draft(.markPaid, "bill")
        
        #expect(income.type == .income)
        #expect(income.title == "salary")
        #expect(income.amount == 1_500)
        #expect(income.currency == "USD")
        #expect(income.day == "2026-12-12")
        #expect(expense.type == .spend)
        #expect(expense.amount == 1_500)
        #expect(output(.receive, "regular_income", "").isEmpty)
        #expect(output(.skip, "regular_income", "1500").isEmpty)
    }
    
    @Test func aPaidChargeIsMarkedAgainOnlyWithAnotherAmount() {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        netflix.setPaidAmount(100, on: Fixture.day("2026-12-05"))
        let maps = ContextMaps(payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix])
        let row: (String, String, String) -> WriteTarget? = { amount, currency, date in
            let op = AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, date: date, amount: amount, currency: currency)
            return action(op, maps: maps, snapshot: snapshot)?.rows.first
        }
        let charge = TargetRef.charge(payment: netflix.id, day: "2026-12-05")
        let old = FactValue.money(MoneyValue(amount: 100, code: "RUB"))
        
        #expect(row("", "", "") == WriteTarget(ref: charge, isAlready: true))
        #expect(row("100", "RUB", "") == WriteTarget(ref: charge, isAlready: true))
        #expect(row("120", "", "") == WriteTarget(ref: charge, effect: old))
        #expect(row("100", "EUR", "") == WriteTarget(ref: charge, effect: old))
        #expect(row("", "", "2026-11-05") == WriteTarget(ref: .charge(payment: netflix.id, day: "2026-11-05")))
    }
    
    @Test func adjustingTheBalanceCreatesOneRecordWithTheNamedAmount() throws {
        let card = try #require(action(AssistantOp(kind: .act, type: "balance", action: .adjustBalance, amount: "45000"), snapshot: AssistantSnapshot.reading(today: today)))
        let id = try #require(card.rows.first?.createID)
        
        #expect(card.amount == 45_000)
        #expect(card.currencyCode == nil)
        #expect(card.rows == [WriteTarget(ref: .balanceRecord(id), createID: id)])
    }
    
    @Test func namedAmountsKeepTheirCurrency() throws {
        let netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        let maps = ContextMaps(payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix])
        let card: (AssistantOp) -> ActionCard? = { op in action(op, maps: maps, snapshot: snapshot) }
        let dollars = try #require(card(AssistantOp(kind: .act, type: "balance", action: .adjustBalance, amount: "1000", currency: "usd")))
        let paused = try #require(card(AssistantOp(kind: .act, type: "subscription", action: .pause, ref: 1, amount: "15", currency: "EUR")))
        let json = try AssistantPayload.action(dollars).jsonString()
        
        #expect(dollars.amount == 1_000)
        #expect(dollars.currencyCode == "USD")
        #expect(card(AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, amount: "15", currency: "EUR"))?.currencyCode == "EUR")
        #expect(card(AssistantOp(kind: .act, type: "balance", action: .adjustBalance, currency: "USD"))?.currencyCode == nil)
        #expect(paused.amount == nil)
        #expect(paused.currencyCode == nil)
        #expect(json.contains(#""currencyCode":"USD""#))
        #expect(AssistantPayload(jsonString: json) == .action(dollars))
    }
    
    @Test func aCurrencyTheAppDoesNotListDropsTheNamedAmount() throws {
        let netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        let salary = Fixture.plan("Salary")
        let maps = ContextMaps(payments: [1: netflix.id], plans: [1: salary.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix], plans: [salary])
        let card: (AssistantOp) -> ActionCard? = { op in action(op, maps: maps, snapshot: snapshot) }
        let unlisted = [
            AssistantOp(kind: .act, type: "balance", action: .adjustBalance, amount: "1000", currency: "XYZ"),
            AssistantOp(kind: .act, type: "balance", action: .adjustBalance, amount: "1000", currency: "dollars"),
            AssistantOp(kind: .act, type: "subscription", action: .markPaid, ref: 1, amount: "15", currency: "XYZ"),
            AssistantOp(kind: .act, type: "regular_income", action: .receive, ref: 1, amount: "85000", currency: "XYZ")
        ]
        
        for op in unlisted {
            let dropped = try #require(card(op))
            #expect(dropped.amount == nil)
            #expect(dropped.currencyCode == nil)
        }
        let listed = try #require(card(AssistantOp(kind: .act, type: "regular_income", action: .receive, ref: 1, amount: "85000", currency: "rub")))
        #expect(listed.amount == 85_000)
        #expect(listed.currencyCode == "RUB")
    }
    
    @Test func aBulkCountsOnlyRowsNotYetInTheAskedState() {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        netflix.isArchived = true
        netflix.pauses = [PausePeriod(start: Fixture.day("2026-12-01"))]
        var gym = Fixture.payment(name: "Gym", first: "2026-02-10")
        gym.isArchived = true
        gym.pauses = [PausePeriod(start: Fixture.day("2026-12-01"))]
        let spotify = Fixture.payment(name: "Spotify", first: "2026-03-01")
        let music = Fixture.payment(name: "Music", first: "2026-04-01")
        let maps = ContextMaps(payments: [1: netflix.id, 2: spotify.id, 3: music.id])
        let bulk: (AssistantOp, [Payment]) -> Bool? = { op, payments in
            action(op, maps: maps, snapshot: AssistantSnapshot.reading(today: today, payments: payments))?.isBulk
        }
        
        #expect(bulk(AssistantOp(kind: .act, type: "subscription", action: .pause, refs: [1, 2], all: true), [netflix, spotify, music]) == false)
        #expect(bulk(AssistantOp(kind: .act, type: "subscription", action: .pause, refs: [1, 2, 3], all: true), [netflix, spotify, music]) == true)
        #expect(bulk(AssistantOp(kind: .act, type: "subscription", action: .pause, all: true), [netflix, gym]) == false)
    }
    
    // MARK: - Days
    
    @Test func aDatedDeleteOfAPaymentOnlyLinksToItBecauseAPaidMarkStays() {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        netflix.setPaidAmount(120, on: Fixture.day("2026-11-05"))
        let spotify = Fixture.payment(name: "Spotify", first: "2026-01-10")
        let maps = ContextMaps(payments: [1: netflix.id, 2: spotify.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix, spotify])
        let cards: (AssistantOp) -> [AssistantPayload] = { op in DeleteTool().run(op, maps: maps, snapshot: snapshot).cards }
        
        #expect(cards(AssistantOp(kind: .delete, type: "subscription", ref: 1, date: "2026-11-05")) == [.link(LinkCard(target: .payment(netflix.id)))])
        #expect(cards(AssistantOp(kind: .delete, type: "subscription", all: true, from: "2026-10-01", to: "2026-11-30")) == [.link(LinkCard(screen: .subscriptions))])
        #expect(deletion(AssistantOp(kind: .delete, type: "subscription", ref: 1), maps: maps, snapshot: snapshot)?.rows.map(\.ref) == [.payment(netflix.id)])
    }
    
    @Test func aDatedEditOfAPaymentTargetsItsPaidCharge() throws {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        let paid = try #require(Decimal(string: "12.99"))
        netflix.setPaidAmount(paid, on: Fixture.day("2026-11-05"))
        netflix.setPaidAmount(120, on: Fixture.day("2026-10-05"))
        netflix.setPaidAmount(5, on: Fixture.day("2026-11-06"))
        let maps = ContextMaps(payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix])
        let november = TargetRef.charge(payment: netflix.id, day: "2026-11-05")
        let october = TargetRef.charge(payment: netflix.id, day: "2026-10-05")
        let targets: (AssistantOp) -> [TargetRef?] = { op in changes(op, maps: maps, snapshot: snapshot).map(\.target) }
        let amount = DraftFields(amount: "15")
        
        #expect(targets(AssistantOp(kind: .edit, type: "subscription", ref: 1, date: "2026-11-06", fields: amount)).isEmpty)
        #expect(targets(AssistantOp(kind: .edit, type: "subscription", ref: 1, pick: .largest, from: "2026-10-01", to: "2026-11-30", fields: amount)) == [october])
        #expect(targets(AssistantOp(kind: .edit, type: "subscription", ref: 1, pick: .newest, from: "2026-10-01", to: "2026-11-30", fields: amount)) == [november])
        
        let edit = AssistantOp(kind: .edit, type: "subscription", ref: 1, date: "2026-11-05", fields: DraftFields(title: "Hulu", amount: "15", cycle: "yearly"))
        #expect(changes(edit, maps: maps, snapshot: snapshot) == [ChangeCard(
            target: november,
            proposal: DraftPayload(id: .charge(payment: netflix.id, day: "2026-11-05"), type: .subscription, amount: 15),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: paid, code: "RUB")), after: .money(MoneyValue(amount: 15, code: "RUB")))]
        )])
        
        let unpaid = AssistantOp(kind: .edit, type: "subscription", ref: 1, date: "2026-12-05", fields: DraftFields(amount: "15"))
        #expect(EditTool().run(unpaid, maps: maps, snapshot: snapshot).cards == [.link(LinkCard(target: .payment(netflix.id)))])
        #expect(OpenTool().run(AssistantOp(kind: .open, type: "subscription", ref: 1, date: "2026-11-05"), maps: maps, snapshot: snapshot).cards == [.link(LinkCard(target: .payment(netflix.id)))])
    }
    
    @Test func aChargeEditNeverProposesACurrency() throws {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        let paid = try #require(Decimal(string: "12.99"))
        netflix.setPaidAmount(paid, on: Fixture.day("2026-11-05"))
        let maps = ContextMaps(payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix])
        let charge = TargetRef.charge(payment: netflix.id, day: "2026-11-05")
        let id = UUID.charge(payment: netflix.id, day: "2026-11-05")
        let edit: (DraftFields) -> [ChangeCard] = { fields in
            changes(AssistantOp(kind: .edit, type: "subscription", ref: 1, date: "2026-11-05", fields: fields), maps: maps, snapshot: snapshot)
        }
        let unsure = [ChangeCard(target: charge, proposal: DraftPayload(id: id, type: .subscription, marks: [.currency]))]
        
        #expect(edit(DraftFields(amount: "15", currency: "rub", unsure: [.currency])) == [ChangeCard(
            target: charge,
            proposal: DraftPayload(id: id, type: .subscription, amount: 15),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: paid, code: "RUB")), after: .money(MoneyValue(amount: 15, code: "RUB")))]
        )])
        #expect(edit(DraftFields(amount: "15", currency: "EUR")) == unsure)
        #expect(edit(DraftFields(currency: "EUR")) == unsure)
        #expect(edit(DraftFields(amount: "15", currency: "XYZ")) == unsure)
    }
    
    @Test func aDatedEditOrDeleteOfARegularIncomeTargetsItsReceipt() {
        let salary = Fixture.plan("Salary")
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-06", plan: salary, planDay: "2026-12-05", planAmount: 90_000)
        let bonus = Fixture.record(.income, 1_000, on: "2026-12-05", note: "Bonus")
        let maps = ContextMaps(plans: [1: salary.id])
        let snapshot = AssistantSnapshot.reading(today: today, plans: [salary], incomes: [receipt, bonus])
        let dated = AssistantOp(kind: .delete, type: "regular_income", ref: 1, all: true, date: "2026-12-05")
        let rows: (AssistantOp) -> [TargetRef] = { op in deletion(op, maps: maps, snapshot: snapshot)?.rows.map(\.ref) ?? [] }
        let need: (AssistantOp) -> JournalNeed = { op in AssistantJournalWindow.need(for: [op], maps: maps, today: today, calendar: Fixture.calendar) }
        
        #expect(rows(dated) == [.income(receipt.id)])
        #expect(deletion(dated, maps: maps, snapshot: snapshot)?.isBulk == false)
        #expect(rows(AssistantOp(kind: .delete, type: "regular_income", ref: 1, date: "2026-12-06")).isEmpty)
        #expect(rows(AssistantOp(kind: .delete, type: "regular_income", ref: 1, date: "2026-11-05")).isEmpty)
        #expect(rows(AssistantOp(kind: .delete, type: "regular_income", ref: 1)) == [.plan(salary.id)])
        #expect(need(dated) == .all)
        #expect(need(AssistantOp(kind: .delete, type: "regular_income", ref: 1)) == JournalNeed.none)
        
        let edit = AssistantOp(kind: .edit, type: "regular_income", ref: 1, from: "2026-12-01", to: "2026-12-31", fields: DraftFields(note: "Main job", amount: "85000", cycle: "weekly"))
        #expect(changes(edit, maps: maps, snapshot: snapshot) == [ChangeCard(
            target: .income(receipt.id),
            proposal: DraftPayload(id: receipt.id, type: .income, amount: 85_000, currency: "RUB"),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: 90_000, code: "RUB")), after: .money(MoneyValue(amount: 85_000, code: "RUB")))]
        )])
        
        let unreceived = AssistantOp(kind: .edit, type: "regular_income", ref: 1, date: "2026-11-05", fields: DraftFields(amount: "85000"))
        #expect(EditTool().run(unreceived, maps: maps, snapshot: snapshot).cards == [.link(LinkCard(target: .plan(salary.id)))])
    }
    
    @Test func aPickWithinOneNamedItemTargetsItsChargesOrReceipts() {
        var netflix = Fixture.payment(name: "Netflix", first: "2026-01-05")
        netflix.setPaidAmount(130, on: Fixture.day("2026-10-05"))
        netflix.setPaidAmount(120, on: Fixture.day("2026-11-05"))
        let salary = Fixture.plan("Salary")
        let november = Fixture.record(.income, 90_000, on: "2026-11-06", plan: salary, planDay: "2026-11-05", planAmount: 90_000)
        let december = Fixture.record(.income, 90_000, on: "2026-12-05", plan: salary, planDay: "2026-12-05", planAmount: 90_000)
        let maps = ContextMaps(payments: [1: netflix.id], plans: [1: salary.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix], plans: [salary], incomes: [november, december])
        let latestSalary = AssistantOp(kind: .edit, type: "regular_income", ref: 1, pick: .newest, fields: DraftFields(amount: "85000"))
        let charge: (PickKind) -> [TargetRef] = { pick in
            changes(AssistantOp(kind: .edit, type: "subscription", ref: 1, pick: pick, fields: DraftFields(amount: "125")), maps: maps, snapshot: snapshot).compactMap(\.target)
        }
        
        #expect(changes(latestSalary, maps: maps, snapshot: snapshot) == [ChangeCard(
            target: .income(december.id),
            proposal: DraftPayload(id: december.id, type: .income, amount: 85_000, currency: "RUB"),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: 90_000, code: "RUB")), after: .money(MoneyValue(amount: 85_000, code: "RUB")))]
        )])
        #expect(AssistantJournalWindow.need(for: [latestSalary], maps: maps, today: today, calendar: Fixture.calendar) == .all)
        #expect(DeleteTool().run(AssistantOp(kind: .delete, type: "subscription", ref: 1, pick: .newest), maps: maps, snapshot: snapshot).cards == [.link(LinkCard(target: .payment(netflix.id)))])
        #expect(deletion(AssistantOp(kind: .delete, type: "regular_income", ref: 1, pick: .newest), maps: maps, snapshot: snapshot)?.rows.map(\.ref) == [.income(december.id)])
        #expect(charge(.newest) == [.charge(payment: netflix.id, day: "2026-11-05")])
        #expect(charge(.largest) == [.charge(payment: netflix.id, day: "2026-10-05")])
    }
    
    @Test func aPickAmongSeveralNamedItemsPicksOneOfThem() {
        let netflix = Fixture.payment(name: "Netflix", amount: 100, first: "2026-01-05")
        let spotify = Fixture.payment(name: "Spotify", amount: 300, first: "2026-01-10")
        let salary = Fixture.plan("Salary")
        let rent = Fixture.plan("Rent", amount: 30_000, first: "2026-10-01")
        let receipt = Fixture.record(.income, 90_000, on: "2026-12-05", plan: salary, planDay: "2026-12-05", planAmount: 90_000)
        let maps = ContextMaps(payments: [1: netflix.id, 2: spotify.id], plans: [1: salary.id, 2: rent.id])
        let snapshot = AssistantSnapshot.reading(today: today, payments: [netflix, spotify], plans: [salary, rent], incomes: [receipt])
        let latest = AssistantOp(kind: .edit, type: "regular_income", refs: [1, 2], pick: .newest, fields: DraftFields(amount: "35000"))
        
        #expect(deletion(AssistantOp(kind: .delete, type: "subscription", refs: [1, 2], pick: .largest), maps: maps, snapshot: snapshot)?.rows.map(\.ref) == [.payment(spotify.id)])
        #expect(changes(latest, maps: maps, snapshot: snapshot).compactMap(\.target) == [.plan(rent.id)])
        #expect(AssistantJournalWindow.need(for: [latest], maps: maps, today: today, calendar: Fixture.calendar) == JournalNeed.none)
    }
    
    // MARK: - Edits
    
    @Test func editsChangeTheOpsTargetAndListOnlyChangedFields() throws {
        let netflix = Fixture.payment(name: "Netflix", amount: Decimal(string: "9.99"), code: "EUR")
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let maps = ContextMaps(categories: [1: food.id], payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(today: today, categories: [food], payments: [netflix])
        let changed = try #require(changes(AssistantOp(kind: .edit, type: "subscription", ref: 1, fields: DraftFields(amount: "12.99")), maps: maps, snapshot: snapshot).first)
        let old = try #require(Decimal(string: "9.99"))
        let new = try #require(Decimal(string: "12.99"))
        
        #expect(changed.target == .payment(netflix.id))
        #expect(changed.proposal == DraftPayload(id: netflix.id, type: .subscription, amount: new, currency: "EUR"))
        #expect(changed.lines == [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: old, code: "EUR")), after: .money(MoneyValue(amount: new, code: "EUR")))])
        
        let same = [AssistantOp(kind: .edit, type: "subscription", ref: 1), AssistantOp(kind: .edit, type: "subscription", ref: 1, fields: DraftFields(title: "Netflix", amount: "9.99"))]
        for op in same {
            #expect(EditTool().run(op, maps: maps, snapshot: snapshot).cards == [.link(LinkCard(target: .payment(netflix.id)))])
        }
        
        let wrongKind = try #require(changes(AssistantOp(kind: .edit, type: "subscription", ref: 1, fields: DraftFields(category: 1)), maps: maps, snapshot: snapshot).first)
        #expect(wrongKind.proposal?.categoryID == nil)
        #expect(wrongKind.proposal?.marks == [.category])
        
    }
    
    @Test func aWriteThatMatchesNothingShowsAnEmptyCard() {
        let tools: [(tool: any AssistantTool, op: AssistantOp)] = [
            (EditTool(), AssistantOp(kind: .edit, type: "spend", words: ["pizza"], fields: DraftFields(amount: "5"))),
            (EditTool(), AssistantOp(kind: .edit, type: "income", all: true, words: ["bonus"], fields: DraftFields(category: 1))),
            (ActTool(), AssistantOp(kind: .act, type: "spend", action: .repeatToday, words: ["pizza"])),
            (DeleteTool(), AssistantOp(kind: .delete, type: "spend", words: ["pizza"]))
        ]
        let outputs = tools.map { $0.tool.run($0.op, maps: ContextMaps(), snapshot: .reading(today: today)) }
        
        #expect(outputs.allSatisfy { $0.isEmpty && $0.cards.count == 1 })
        #expect(outputs[0].cards == [.action(ActionCard(action: .change, query: SearchQuery(intent: .find, kinds: [.spending], words: ["pizza"], preset: .allTime)))])
        #expect(outputs[1].cards == [.action(ActionCard(action: .change, query: SearchQuery(intent: .find, kinds: [.income], words: ["bonus"], preset: .allTime)))])
    }
    
    @Test func aRepaymentEditInAnotherCurrencyKeepsTheAmountAndMarksTheCurrency() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "USD")
        let repayment = DebtPayment(debtID: loan.id, amount: 40, currencyCode: "USD", day: Fixture.day("2026-12-01"))
        let maps = ContextMaps(debts: [1: loan.id])
        let snapshot = AssistantSnapshot.reading(today: today, debts: [loan], debtPayments: [loan.id: [repayment]])
        let edit: (DraftFields) -> [ChangeCard] = { fields in
            changes(AssistantOp(kind: .edit, type: "repayment", ref: 1, fields: fields), maps: maps, snapshot: snapshot)
        }
        let dated = ChangeCard(
            target: .repayment(repayment.id),
            proposal: DraftPayload(id: repayment.id, type: .repayment, day: "2026-12-02", marks: [.currency]),
            lines: [ChangeLine(field: .record(.date), before: .day("2026-12-01"), after: .day("2026-12-02"))]
        )
        
        #expect(edit(DraftFields(amount: "50", currency: "EUR", date: "2026-12-02")) == [dated])
        #expect(edit(DraftFields(amount: "50", currency: "XYZ", date: "2026-12-02")) == [dated])
        #expect(edit(DraftFields(amount: "50", currency: "usd")) == [ChangeCard(
            target: .repayment(repayment.id),
            proposal: DraftPayload(id: repayment.id, type: .repayment, amount: 50),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: 40, code: "USD")), after: .money(MoneyValue(amount: 50, code: "USD")))]
        )])
    }
    
    @Test func aDebtChangesItsSideAndItsCategoryMustFit() {
        let car = Debt(name: "Car", category: .carLoan, amount: 1_000, currencyCode: "RUB")
        let anna = Debt(name: "Анна", category: .personal, amount: 300, currencyCode: "RUB")
        let maps = ContextMaps(debts: [1: car.id, 2: anna.id])
        let snapshot = AssistantSnapshot.reading(today: today, debts: [car, anna])
        let edit: (Int, DraftFields) -> [ChangeCard] = { ref, fields in
            changes(AssistantOp(kind: .edit, type: "debt", ref: ref, fields: fields), maps: maps, snapshot: snapshot)
        }
        let side = ChangeLine(field: .record(.direction), before: .text("borrowed"), after: .text("lent"))
        let deposit = ChangeLine(field: .record(.code), before: .text("carLoan"), after: .text("deposit"))
        
        #expect(edit(2, DraftFields(direction: "lent")) == [ChangeCard(
            target: .debt(anna.id),
            proposal: DraftPayload(id: anna.id, type: .debt, direction: .lent),
            lines: [side]
        )])
        #expect(edit(1, DraftFields(direction: "lent", unsure: [.direction])) == [ChangeCard(
            target: .debt(car.id),
            proposal: DraftPayload(id: car.id, type: .debt, direction: .lent, marks: [.category, .debtKind]),
            lines: [side]
        )])
        #expect(edit(1, DraftFields(code: "deposit", direction: "lent")) == [ChangeCard(
            target: .debt(car.id),
            proposal: DraftPayload(id: car.id, type: .debt, code: "deposit", direction: .lent),
            lines: [deposit, side]
        )])
        #expect(edit(1, DraftFields(code: "deposit", direction: "borrowed")) == [ChangeCard(
            target: .debt(car.id),
            proposal: DraftPayload(id: car.id, type: .debt, marks: [.category])
        )])
    }
    
    @Test func aRepaidDebtKeepsItsCurrency() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "USD")
        let card = Debt(name: "Card", amount: 500, currencyCode: "USD")
        let maps = ContextMaps(debts: [1: loan.id, 2: card.id])
        let repaid = DebtPayment(debtID: loan.id, amount: 200, currencyCode: "USD", day: Fixture.day("2026-12-01"))
        let snapshot = AssistantSnapshot.reading(today: today, debts: [loan, card], debtPayments: [loan.id: [repaid]])
        let edit: (Int, DraftFields) -> [AssistantPayload] = { ref, fields in
            EditTool().run(AssistantOp(kind: .edit, type: "debt", ref: ref, fields: fields), maps: maps, snapshot: snapshot).cards
        }
        let amount = ChangeCard(
            target: .debt(loan.id),
            proposal: DraftPayload(id: loan.id, type: .debt, amount: 500, currency: "USD"),
            lines: [ChangeLine(field: .record(.amount), before: .money(MoneyValue(amount: 1_000, code: "USD")), after: .money(MoneyValue(amount: 500, code: "USD")))]
        )
        let named = ChangeCard(
            target: .debt(loan.id),
            proposal: DraftPayload(id: loan.id, type: .debt, title: "Bank"),
            lines: [ChangeLine(field: .record(.title), before: .text("Loan"), after: .text("Bank"))]
        )
        
        #expect(edit(1, DraftFields(amount: "500", currency: "EUR")) == [.link(LinkCard(target: .debt(loan.id)))])
        #expect(edit(1, DraftFields(currency: "EUR")) == [.link(LinkCard(target: .debt(loan.id)))])
        #expect(edit(1, DraftFields(title: "Bank", amount: "500", currency: "EUR")) == [.change(named)])
        #expect(edit(1, DraftFields(amount: "500")) == [.change(amount)])
        #expect(edit(1, DraftFields(amount: "500", currency: "usd")) == [.change(amount)])
        
        guard case .change(let other)? = edit(2, DraftFields(amount: "300", currency: "EUR")).first else { Issue.record("no change"); return }
        #expect(other.proposal?.currency == "EUR")
        #expect(other.proposal?.amount == 300)
    }
    
    @Test func aLedgerEntryChangesItsKind() {
        let flat = Asset(name: "Flat", currencyCode: "RUB")
        let entry = Fixture.entry(.expense, 500, assetID: flat.id)
        let snapshot = AssistantSnapshot.reading(today: today, assets: [flat], entries: [flat.id: [entry]])
        let lines: (String) -> [ChangeLine]? = { direction in
            changes(AssistantOp(kind: .edit, type: "ledger_entry", ref: 1, fields: DraftFields(direction: direction)), maps: ContextMaps(assets: [1: flat.id]), snapshot: snapshot).first?.lines
        }
        
        #expect(lines("income") == [ChangeLine(field: .record(.direction), before: .text("expense"), after: .text("income"))])
        #expect(lines("lent") == nil)
    }
    
    @Test func aBalanceRecordEditProposesABalanceDraftNeverAnExpense() throws {
        let start = BalanceRecord(amount: 1_000, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9), calendar: Fixture.calendar)
        let correction = BalanceRecord(amount: 2_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        let snapshot = AssistantSnapshot.reading(today: today, balanceRecords: [start, correction])
        let change = try #require(changes(AssistantOp(kind: .edit, type: "balance", fields: DraftFields(amount: "50000")), maps: emptyMaps, snapshot: snapshot).first)
        let proposal = try #require(change.proposal)
        let stored = AssistantPayload(jsonString: try AssistantPayload.change(change).jsonString())
        
        #expect(change.target == .balanceRecord(correction.id))
        #expect(proposal == DraftPayload(id: correction.id, type: .balance, amount: 50_000, currency: "RUB"))
        #expect(!proposal.isPlainExpense)
        #expect(DraftCodec.record(proposal, lists: snapshot.lists) == nil)
        #expect(stored == .change(change))
    }
    
    @Test func settingEditsCheckTheirValues() {
        let snapshot = AssistantSnapshot.reading(today: today, name: "Анна")
        let card: (SettingKey, String) -> ChangeCard? = { key, value in
            changes(AssistantOp(kind: .edit, type: "settings", setting: key, value: value), maps: emptyMaps, snapshot: snapshot).first
        }
        
        #expect(card(.theme, "Light") == ChangeCard(setting: .theme, value: "light", lines: [ChangeLine(field: .setting(.theme), before: .text("dark"), after: .text("light"))]))
        #expect(card(.theme, "purple") == nil)
        #expect(card(.backgroundIntensity, "40%") == ChangeCard(setting: .backgroundIntensity, value: "40", lines: [ChangeLine(field: .setting(.backgroundIntensity), before: .percent(60), after: .percent(40))]))
        #expect(card(.name, "  Аня  ")?.value == "Аня")
        #expect(card(.name, "  Аня  ")?.lines.first?.before == .text("Анна"))
        #expect(card(.balance, "on")?.lines.first == ChangeLine(field: .setting(.balance), before: .text("off"), after: .text("on")))
        #expect(card(.haptics, "maybe") == nil)
    }
    
    // MARK: - Links and Dispatch
    
    @Test func linksCoverEveryScreenAndRecord() {
        let screens: [AssistantScreen] = [
            .trends, .subscriptions, .bills, .oneTime, .regularIncome, .oneTimeIncome, .goals, .assets, .debts, .lent, .settings, .account,
            .appearance, .language, .currency, .entryCurrency, .data, .imports, .export, .paywall, .categories, .balance, .compare,
            .newExpense, .about, .privacy, .terms
        ]
        let netflix = Fixture.payment(name: "Netflix")
        let food = PaymentCategory(kind: .spending, sortOrder: 0)
        let maps = ContextMaps(categories: [1: food.id], payments: [1: netflix.id])
        let snapshot = AssistantSnapshot.reading(
            today: today,
            categories: [food],
            payments: [netflix],
            spends: [spend("Taxi", 5, on: "2026-12-14", at: 9), spend("Taxi", 6, on: "2026-12-13", at: 9)]
        )
        let link: (AssistantOp) -> [AssistantPayload] = { op in OpenTool().run(op, maps: maps, snapshot: snapshot).cards }
        
        for screen in screens {
            #expect(link(AssistantOp(kind: .open, screen: screen)) == [.link(LinkCard(screen: screen))])
        }
        #expect(link(AssistantOp(kind: .open, type: "subscription", ref: 1)) == [.link(LinkCard(target: .payment(netflix.id)))])
        #expect(link(AssistantOp(kind: .open, type: "spend", words: ["taxi"])) == [.link(LinkCard(screen: .oneTime))])
        #expect(link(AssistantOp(kind: .open, type: "category", ref: 1)) == [.link(LinkCard(screen: .categories, kind: .spending))])
        #expect(link(AssistantOp(kind: .open, type: "import")) == [.link(LinkCard(screen: .imports))])
    }
    
    @Test func debtsWithoutAClearTargetOpenTheListOfTheirSide() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let snapshot = AssistantSnapshot.reading(today: today, debts: [loan])
        let open: (String, MoveDirection?) -> [AssistantPayload] = { type, direction in
            OpenTool().run(AssistantOp(kind: .open, type: type, direction: direction), maps: emptyMaps, snapshot: snapshot).cards
        }
        
        #expect(open("debt", .lent) == [.link(LinkCard(screen: .lent))])
        #expect(open("repayment", .lent) == [.link(LinkCard(screen: .lent))])
        #expect(open("repayment", .borrowed) == [.link(LinkCard(screen: .debts))])
        #expect(open("repayment", nil) == [.link(LinkCard(screen: .debts))])
        #expect(open("debt", .borrowed) == [.link(LinkCard(target: .debt(loan.id)))])
    }
    
    @Test func aRepaymentWithoutItsDebtShowsTheDebtsOfItsSide() {
        let loan = Debt(name: "Loan", amount: 1_000, currencyCode: "RUB")
        let friends = ["Анна", "Иван"].map { Debt(name: $0, kind: .lent, category: .personal, amount: 300, currencyCode: "RUB") }
        let add: (String, [Debt]) -> [AssistantPayload] = { direction, debts in
            let record = DraftFields(type: .repayment, amount: "50", direction: direction)
            return AddTool().run(AssistantOp(kind: .add, records: [record]), maps: emptyMaps, snapshot: .reading(today: today, debts: debts)).cards
        }
        let sides: ([AssistantPayload]) -> [DebtKind?] = { cards in
            cards.compactMap { card in
                guard case .show(let show) = card else { return nil }
                return show.query.debtKind
            }
        }
        
        #expect(sides(add("lent", [loan] + friends)) == [.lent])
        #expect(sides(add("", [loan] + friends)) == [.borrowed, .lent])
        #expect(sides(add("", [])) == [nil])
        guard case .drafts(let card)? = add("borrowed", [loan] + friends).first else { Issue.record("no draft for the only debt"); return }
        #expect(card.drafts.map(\.debtID) == [loan.id])
        #expect(card.drafts.map(\.marks) == [[.debt]])
    }
    
    @Test func aRepaymentWithoutAnyOpenDebtBecomesAPlainRecord() {
        let friend = Debt(name: "Анна", kind: .lent, category: .personal, amount: 300, currencyCode: "RUB")
        let add: (String, String, [Debt]) -> [AssistantPayload] = { direction, amount, debts in
            let record = DraftFields(type: .repayment, title: "Анна", amount: amount, date: "2026-12-10", direction: direction)
            return AddTool().run(AssistantOp(kind: .add, records: [record]), maps: emptyMaps, snapshot: .reading(today: today, debts: debts)).cards
        }
        let draft: ([AssistantPayload]) -> DraftPayload? = { cards in
            guard case .drafts(let card)? = cards.first else { return nil }
            return card.drafts.first
        }
        let back = draft(add("lent", "5000", []))
        let given = draft(add("borrowed", "5000", [friend]))
        
        #expect(back?.type == .income)
        #expect(back?.title == "Анна")
        #expect(back?.amount == 5_000)
        #expect(back?.day == "2026-12-10")
        #expect(given?.type == .spend)
        #expect(given?.day == "2026-12-10")
        guard case .show(let empty)? = add("borrowed", "", [friend]).first else { Issue.record("no debts card"); return }
        #expect(empty.query.debtKind == .borrowed)
        #expect(empty.items.isEmpty)
    }
    
    @Test func recordsThatBecameNoDraftAreShownOrCounted() {
        let debts = ["Loan", "Card"].map { Debt(name: $0, amount: 1_000, currencyCode: "RUB") }
        let coffee = DraftFields(type: .spend, title: "Coffee", amount: "200")
        let repaid = DraftFields(type: .repayment, amount: "5000", direction: "borrowed")
        let withdrawal = DraftFields(type: .goalWithdrawal, amount: "50")
        let add: ([DraftFields]) -> ToolOutput = { records in
            AddTool().run(AssistantOp(kind: .add, records: records), maps: emptyMaps, snapshot: .reading(today: today, debts: debts))
        }
        let mixed = add([coffee, repaid, repaid, withdrawal])
        
        #expect(mixed.cards.count == 2)
        guard case .drafts(let card)? = mixed.cards.first, case .show(let show)? = mixed.cards.last else { Issue.record("no draft with the debts"); return }
        #expect(card.drafts.map(\.title) == ["Coffee"])
        #expect(show.query.debtKind == .borrowed)
        #expect(show.items.count == 2)
        #expect(mixed.leftOut == 1)
        #expect(!mixed.isEmpty)
        #expect(add([coffee]).leftOut == 0)
        #expect(add([withdrawal]) == ToolOutput(leftOut: 1))
    }
    
    @Test func categoriesAndImportsAreNeverDeletedHere() {
        let snapshot = AssistantSnapshot.reading(today: today)
        
        #expect(DeleteTool().run(AssistantOp(kind: .delete, type: "category", ref: 1), maps: emptyMaps, snapshot: snapshot).cards.isEmpty)
        #expect(DeleteTool().run(AssistantOp(kind: .delete, type: "import"), maps: emptyMaps, snapshot: snapshot).cards.isEmpty)
    }
    
    @Test func toolsRunEveryOpInOrderAndWriteNothing() throws {
        let taxi = spend("Taxi", 5, on: "2026-12-14", at: 9)
        let snapshot = AssistantSnapshot.reading(today: today, spends: [taxi])
        let ops = [
            AssistantOp(kind: .add, records: [DraftFields(title: "Coffee", amount: "4.50")]),
            AssistantOp(kind: .open, screen: .account),
            AssistantOp(kind: .delete, type: "spend", words: ["taxi"])
        ]
        let outputs = AssistantTools.run(ops, maps: emptyMaps, snapshot: snapshot)
        
        #expect(outputs.count == 3)
        guard case .drafts(let drafts)? = outputs[0].cards.first else { Issue.record("no drafts"); return }
        let draft = try #require(drafts.drafts.first)
        #expect(draft.type == .spend)
        #expect(draft.title == "Coffee")
        #expect(draft.amount == Decimal(string: "4.5"))
        #expect(draft.currency == Usage.baseCode)
        #expect(draft.day == "2026-12-15")
        #expect(draft.isPlainExpense)
        #expect(outputs[1].cards == [.link(LinkCard(screen: .account))])
        #expect(outputs[2].cards == [.deletion(DeletionCard(type: .spend, rows: [WriteTarget(ref: .spend(taxi.id), words: "Taxi 5 RUB 2026-12-14", name: "Taxi")], query: SearchQuery(intent: .find, kinds: [.spending], words: ["taxi"], preset: .allTime)))])
        #expect(outputs.allSatisfy { $0.section == nil && !$0.isEmpty })
    }
    
    // MARK: - Helpers
    
    private func spend(_ note: String, _ amount: Decimal, on day: String, at hour: Double) -> Spend {
        Spend(amount: amount, currencyCode: Usage.baseCode, day: Fixture.day(day), note: note, createdAt: Fixture.moment(day, hour))
    }
    
    private func deletion(_ op: AssistantOp, maps: ContextMaps? = nil, snapshot: AssistantSnapshot) -> DeletionCard? {
        guard case .deletion(let card)? = DeleteTool().run(op, maps: maps ?? emptyMaps, snapshot: snapshot).cards.first else { return nil }
        return card
    }
    
    private func action(_ op: AssistantOp, maps: ContextMaps? = nil, snapshot: AssistantSnapshot) -> ActionCard? {
        guard case .action(let card)? = ActTool().run(op, maps: maps ?? emptyMaps, snapshot: snapshot).cards.first else { return nil }
        return card
    }
    
    private func changes(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> [ChangeCard] {
        EditTool().run(op, maps: maps, snapshot: snapshot).cards.compactMap { card in
            guard case .change(let change) = card else { return nil }
            return change
        }
    }
}
