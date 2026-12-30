//
//  DraftItemTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct DraftItemTests {
    private var categories: [PaymentCategory] {
        [
            PaymentCategory(id: taxi, kind: .spending, sortOrder: 0),
            PaymentCategory(id: salary, kind: .income, sortOrder: 0),
            PaymentCategory(id: streaming, kind: .subscription, sortOrder: 0),
            PaymentCategory(id: rent, kind: .expense, sortOrder: 0)
        ]
    }
    
    private var maps: ContextMaps {
        ContextMaps(categories: [1: taxi, 3: salary, 4: streaming, 5: rent], goals: [1: trip.id, 2: car.id])
    }
    
    private let taxi = UUID()
    private let salary = UUID()
    private let streaming = UUID()
    private let rent = UUID()
    private let today = Fixture.moment("2026-12-09", 21)
    private let trip = Goal(name: "Trip", currencyCode: "EUR", target: 2000)
    private let car = Goal(name: "Car", currencyCode: "GEL")
    
    // MARK: - Records
    
    @Test func spendsAndIncomesBecomeJournalRecords() throws {
        let draft = try #require(item(DraftFields(type: .spend, title: "Taxi", amount: "500", date: "2026-12-08", category: 1)))
        guard case .spend(let spend) = draft.record else { Issue.record("not a spend"); return }
        
        #expect(spend.kind == .spending)
        #expect(spend.amount == 500)
        #expect(spend.currencyCode == "GEL")
        #expect(spend.day == Fixture.day("2026-12-08"))
        #expect(spend.categoryID == taxi)
        #expect(spend.note == "Taxi")
        #expect(draft.marks.isEmpty)
        #expect(draft.id == spend.id)
        
        let income = try #require(item(DraftFields(type: .income, title: "Bonus", amount: "100", currency: "usd", category: 3)))
        guard case .spend(let record) = income.record else { Issue.record("not an income"); return }
        #expect(record.kind == .income)
        #expect(record.currencyCode == "USD")
        #expect(record.day == Fixture.day("2026-12-09"))
        #expect(record.categoryID == salary)
    }
    
    @Test func doubtfulValuesAreMarkedNotGuessed() throws {
        let draft = try #require(item(DraftFields(type: .spend, title: "Lunch", currency: "XYZ", date: "2026-12-20", unsure: [.title, .category])))
        guard case .spend(let spend) = draft.record else { Issue.record("not a spend"); return }
        
        #expect(spend.currencyCode == "GEL")
        #expect(spend.day == Fixture.day("2026-12-09"))
        #expect(draft.marks == [.amount, .currency, .date, .note, .category])
        #expect(item(DraftFields(type: .spend, title: "Lunch", amount: "12", unsure: [.amount, .currency]))?.marks == [.amount, .currency])
        #expect(item(DraftFields(type: .spend, title: "Lunch", amount: "12", date: "2026-08-01"))?.marks == [.date])
    }
    
    @Test func categoriesOfAnotherKindAreNotUsed() throws {
        let draft = try #require(item(DraftFields(type: .spend, title: "Netflix", amount: "10", category: 4)))
        guard case .spend(let spend) = draft.record else { Issue.record("not a spend"); return }
        
        #expect(spend.categoryID == nil)
        #expect(draft.marks == [.category])
        #expect(item(DraftFields(type: .spend, title: "Gift", amount: "10"))?.marks.isEmpty == true)
    }
    
    @Test func recurringPaymentsKeepTheirCycleAndFirstDay() throws {
        let subscription = try #require(item(DraftFields(type: .subscription, title: "Netflix", amount: "9.99", currency: "USD", date: "2027-01-05", cycle: "yearly", category: 4)))
        guard case .payment(let payment) = subscription.record else { Issue.record("not a payment"); return }
        #expect(payment.kind == .subscription)
        #expect(payment.name == "Netflix")
        #expect(payment.amount == Decimal(string: "9.99"))
        #expect(payment.cycle == .yearly)
        #expect(payment.firstBillDate == Fixture.day("2027-01-05"))
        #expect(payment.categoryID == streaming)
        #expect(subscription.marks.isEmpty)
        
        let bill = try #require(item(DraftFields(type: .bill, title: "Rent", amount: "1200", cycle: "nonsense", category: 5)))
        guard case .payment(let rentPayment) = bill.record else { Issue.record("not a payment"); return }
        #expect(rentPayment.kind == .expense)
        #expect(rentPayment.cycle == .monthly)
        #expect(rentPayment.firstBillDate == Fixture.day("2026-12-09"))
        #expect(rentPayment.categoryID == rent)
        #expect(bill.marks == [.cycle])
        
        let income = try #require(item(DraftFields(type: .regularIncome, title: "  Salary  ", amount: "3000", cycle: "monthly", category: 3, unsure: [.cycle])))
        guard case .incomePlan(let plan) = income.record else { Issue.record("not a plan"); return }
        #expect(plan.name == "Salary")
        #expect(plan.categoryID == salary)
        #expect(income.marks == [.cycle])
    }
    
    @Test func aRegularIncomeStartingInThePastIsMarked() throws {
        let past = try #require(item(DraftFields(type: .regularIncome, title: "Salary", amount: "3000", date: "2026-11-15", cycle: "monthly")))
        #expect(past.marks == [.date])
        #expect(payload(past).day == "2026-11-15")
        #expect(item(DraftFields(type: .regularIncome, title: "Salary", amount: "3000", date: "2026-12-15", cycle: "monthly"))?.marks.isEmpty == true)
    }
    
    @Test func amountsFollowTheCurrencyDigits() throws {
        let dollars = try #require(item(DraftFields(type: .spend, title: "Coffee", amount: "9.999", currency: "USD")))
        #expect(payload(dollars).amount == 10)
        #expect(dollars.marks == [.amount])
        
        var yen = snapshot()
        yen.knownCodes = ["JPY"]
        yen.entryCode = "JPY"
        let ramen = try #require(DraftFiller(snapshot: yen, maps: maps).item(from: DraftFields(type: .spend, title: "Ramen", amount: "1500.5", currency: "JPY")))
        #expect(payload(ramen).amount == 1501)
        #expect(ramen.marks == [.amount])
        
        let tiny = try #require(item(DraftFields(type: .spend, title: "Gum", amount: "0.001", currency: "USD")))
        #expect(payload(tiny).amount == nil)
        #expect(tiny.marks.contains(.amount))
        
        let exact = try #require(item(DraftFields(type: .subscription, title: "Music", amount: "4.99", currency: "EUR", cycle: "monthly")))
        #expect(payload(exact).amount == Decimal(string: "4.99"))
        #expect(exact.marks.isEmpty)
    }
    
    @Test func recordsThatCannotBeUsedAreLeftOut() {
        let filler = DraftFiller(snapshot: snapshot(), maps: maps)
        let filled = filler.items(from: [
            DraftFields(type: .spend, title: "Taxi", amount: "500"),
            DraftFields(type: .goalWithdrawal, amount: "50"),
            DraftFields(type: .category, title: "Pets"),
            DraftFields(type: .repayment, amount: "50"),
            DraftFields(type: .balance, amount: "500")
        ])
        
        #expect(filled.items.count == 1)
        #expect(filled.dropped.map(\.type) == [.goalWithdrawal, .category, .repayment, .balance])
    }
    
    // MARK: - Goals
    
    @Test func newGoalsKeepTargetSavedAndOnlyFutureDeadlines() throws {
        let created = try #require(item(DraftFields(type: .newGoal, title: "Car", saved: "300", deadline: "2026-11-01")))
        guard case .goal(let goal, let saved) = created.record else { Issue.record("not a goal"); return }
        #expect(goal.name == "Car")
        #expect(goal.target == nil)
        #expect(goal.deadline == nil)
        #expect(saved == 300)
        #expect(created.marks == [.date])
        
        let dated = try #require(item(DraftFields(type: .newGoal, title: "Laptop", amount: "2000", deadline: "2027-06-01")))
        guard case .goal(let laptop, let laptopSaved) = dated.record else { Issue.record("not a goal"); return }
        #expect(laptop.target == 2000)
        #expect(laptop.deadline == Fixture.day("2027-06-01"))
        #expect(laptopSaved == nil)
        #expect(dated.marks.isEmpty)
    }
    
    @Test func movesUseTheNamedOrTheOnlyGoal() throws {
        let deposit = try #require(item(DraftFields(type: .goalDeposit, amount: "100", goal: 1), goals: [trip, car]))
        guard case .goalMove(let move) = deposit.record else { Issue.record("not a move"); return }
        #expect(move.goalID == trip.id)
        #expect(move.kind == .deposit)
        #expect(move.currencyCode == "EUR")
        #expect(move.amount == 100)
        #expect(payload(deposit).goalID == trip.id)
        #expect(!deposit.needsGoal)
        #expect(!deposit.marks.contains(.goal))
        
        let only = try #require(item(DraftFields(type: .goalWithdrawal, amount: "50"), goals: [trip]))
        guard case .goalMove(let withdrawal) = only.record else { Issue.record("not a move"); return }
        #expect(withdrawal.goalID == trip.id)
        #expect(withdrawal.kind == .withdrawal)
        
        let doubtful = try #require(item(DraftFields(type: .goalDeposit, amount: "100", goal: 1, unsure: [.goal]), goals: [trip, car]))
        #expect(doubtful.marks.contains(.goal))
    }
    
    @Test func movesWithoutAGoalWaitForAChoice() throws {
        let draft = try #require(item(DraftFields(type: .goalDeposit, amount: "100", date: "2026-12-08", unsure: [.goal]), goals: [trip, car]))
        var stored = payload(draft)
        
        #expect(draft.needsGoal)
        #expect(stored.needsGoal)
        #expect(stored.goalID == nil)
        #expect(stored.currency.isEmpty)
        #expect(DraftCodec.record(stored, lists: snapshot(goals: [trip, car]).lists) == nil)
        
        stored.goalID = car.id
        stored.needsGoal = false
        guard case .goalMove(let move) = DraftCodec.record(stored, lists: snapshot(goals: [trip, car]).lists) else { Issue.record("not a move"); return }
        #expect(move.goalID == car.id)
        #expect(move.currencyCode == "GEL")
        #expect(move.day == Fixture.day("2026-12-08"))
        #expect(stored.marks.isEmpty)
    }
    
    @Test func withoutGoalsADepositStartsAGoal() throws {
        let deposit = try #require(item(DraftFields(type: .goalDeposit, title: "Laptop", amount: "500")))
        guard case .goal(let goal, let saved) = deposit.record else { Issue.record("not a goal"); return }
        #expect(deposit.type == .newGoal)
        #expect(goal.name == "Laptop")
        #expect(saved == 500)
        #expect(deposit.marks.isEmpty)
        #expect(item(DraftFields(type: .goalWithdrawal, amount: "50")) == nil)
        #expect(item(DraftFields(type: .goalDeposit, title: "Laptop")) == nil)
    }
    
    @Test func theOnlyGoalIsMarkedWhenTheNoteNamesAnother() throws {
        let other = try #require(item(DraftFields(type: .goalDeposit, title: "Laptop", amount: "100"), goals: [trip]))
        #expect(payload(other).goalID == trip.id)
        #expect(other.marks.contains(.goal))
        #expect(item(DraftFields(type: .goalDeposit, title: "trip", amount: "100"), goals: [trip])?.marks.isEmpty == true)
    }
    
    // MARK: - New Types
    
    @Test func debtsAssetsAndCategoriesBecomeRecords() throws {
        let debt = try #require(item(DraftFields(type: .debt, title: "Car loan", amount: "5000", saved: "1200", currency: "USD", dueDate: "2027-06-01", code: "carLoan", direction: "borrowed")))
        guard case .debt(let loan, let repaid) = debt.record else { Issue.record("not a debt"); return }
        #expect(loan.kind == .borrowed)
        #expect(loan.category == .carLoan)
        #expect(loan.amount == 5000)
        #expect(loan.currencyCode == "USD")
        #expect(loan.dueDate == Fixture.day("2027-06-01"))
        #expect(repaid == 1200)
        #expect(debt.marks.isEmpty)
        
        let unknown = try #require(item(DraftFields(type: .debt, title: "Friend", amount: "300", code: "mystery", direction: "lent")))
        guard case .debt(let friend, _) = unknown.record else { Issue.record("not a debt"); return }
        #expect(friend.kind == .lent)
        #expect(friend.category == .other)
        #expect(unknown.marks == [.category])
        
        let flat = try #require(item(DraftFields(type: .asset, title: "Flat", code: "realEstate")))
        guard case .asset(let asset) = flat.record else { Issue.record("not an asset"); return }
        #expect(asset.amount == nil)
        #expect(asset.category == .realEstate)
        #expect(flat.marks.isEmpty)
        
        let category = try #require(item(DraftFields(type: .category, title: "Pets", code: "one_time")))
        #expect(category.record == .category(name: "Pets", kind: .spending))
        #expect(item(DraftFields(type: .category, title: "", code: "one_time")) == nil)
    }
    
    @Test func aDebtWithoutItsSideOrWithAForeignCategoryIsMarked() throws {
        let debt: (String, String) -> (debt: Debt, marks: Set<AIField>)? = { code, direction in
            guard let item = item(DraftFields(type: .debt, title: "Анна", amount: "300", code: code, direction: direction)), case .debt(let debt, _) = item.record else { return nil }
            return (debt, item.marks)
        }
        
        let unsaid = try #require(debt("personal", ""))
        #expect(unsaid.debt.kind == .borrowed)
        #expect(unsaid.marks == [.debtKind])
        
        let mortgage = try #require(debt("mortgage", "lent"))
        #expect(mortgage.debt.kind == .lent)
        #expect(mortgage.debt.category == .other)
        #expect(mortgage.marks == [.category])
        
        let deposit = try #require(debt("deposit", "lent"))
        #expect(deposit.debt.category == .deposit)
        #expect(deposit.marks.isEmpty)
        #expect(debt("deposit", "borrowed")?.debt.category == .other)
        #expect(debt("", "borrowed")?.marks == [.category])
    }
    
    @Test func aRepaymentFindsItsDebtByNumberOrAsTheOnlyOneOfItsSide() {
        let loan = Debt(name: "Loan", amount: 1000, currencyCode: "GEL")
        let anna = Debt(name: "Анна", kind: .lent, category: .personal, amount: 300, currencyCode: "GEL")
        let ivan = Debt(name: "Иван", kind: .lent, category: .personal, amount: 200, currencyCode: "GEL")
        var stored = snapshot()
        stored.debts = [loan, anna, ivan]
        let maps = ContextMaps(debts: [1: loan.id, 2: anna.id, 3: ivan.id])
        let found: (Int, String) -> (debtID: UUID, marks: Set<AIField>)? = { number, direction in
            let fields = DraftFields(type: .repayment, amount: "50", debt: number, direction: direction)
            guard let item = DraftFiller(snapshot: stored, maps: maps).item(from: fields), case .repayment(let payment) = item.record else { return nil }
            return (payment.debtID, item.marks)
        }
        
        #expect(found(2, "lent")?.debtID == anna.id)
        #expect(found(2, "lent")?.marks.isEmpty == true)
        #expect(found(2, "borrowed")?.debtID == anna.id)
        #expect(found(2, "borrowed")?.marks.isEmpty == true)
        #expect(found(0, "borrowed")?.debtID == loan.id)
        #expect(found(0, "borrowed")?.marks == [.debt])
        #expect(found(0, "lent") == nil)
        #expect(found(0, "") == nil)
    }
    
    @Test func aRepaymentOfEverythingTakesWhatIsLeft() {
        let loan = Debt(name: "Loan", amount: 1000, currencyCode: "EUR")
        let anna = Debt(name: "Анна", kind: .lent, category: .personal, amount: 300, currencyCode: "GEL")
        let closed = Debt(name: "Card", category: .card, amount: 100, currencyCode: "GEL")
        var stored = snapshot()
        stored.debts = [loan, anna, closed]
        stored.debtPayments = [
            loan.id: [DebtPayment(debtID: loan.id, amount: 400, currencyCode: "EUR", day: today)],
            closed.id: [DebtPayment(debtID: closed.id, amount: 100, currencyCode: "GEL", day: today)]
        ]
        let maps = ContextMaps(debts: [1: loan.id, 2: anna.id, 3: closed.id])
        let repaid: (String, Int) -> (amount: Decimal, marks: Set<AIField>)? = { amount, number in
            let fields = DraftFields(type: .repayment, amount: amount, debt: number)
            guard let item = DraftFiller(snapshot: stored, maps: maps).item(from: fields), case .repayment(let payment) = item.record else { return nil }
            return (payment.amount, item.marks)
        }
        
        #expect([1, 2, 3].map { repaid("all", $0)?.amount } == [600, 300, 0])
        #expect([1, 2, 3].map { repaid("all", $0)?.marks } == [[], [], [.amount]])
        #expect([1, 2].map { repaid("", $0)?.amount } == [0, 0])
        #expect([1, 2].map { repaid("", $0)?.marks } == [[.amount], [.amount]])
    }
    
    @Test func aRepaymentInAnotherCurrencyIsConvertedToTheDebts() {
        let loan = Debt(name: "Loan", amount: 90_000, currencyCode: "RUB")
        let lari = Debt(name: "Анна", amount: 1_000, currencyCode: "GEL")
        var stored = snapshot()
        stored.debts = [loan, lari]
        let maps = ContextMaps(debts: [1: loan.id, 2: lari.id])
        let repaid: (Int, String, String) -> (payment: DebtPayment, marks: Set<AIField>)? = { debt, amount, currency in
            let fields = DraftFields(type: .repayment, amount: amount, currency: currency, debt: debt)
            guard let item = DraftFiller(snapshot: stored, maps: maps).item(from: fields), case .repayment(let payment) = item.record else { return nil }
            return (payment, item.marks)
        }
        
        #expect(repaid(1, "100", "USD")?.payment.amount == 9_000)
        #expect(repaid(1, "100", "USD")?.payment.currencyCode == "RUB")
        #expect(repaid(1, "100", "USD")?.marks == [.amount, .currency])
        #expect(repaid(1, "0.3333", "USD")?.payment.amount == 30)
        #expect(repaid(2, "100", "USD")?.payment.amount == 0)
        #expect(repaid(2, "100", "USD")?.payment.currencyCode == "GEL")
        #expect(repaid(2, "100", "USD")?.marks == [.amount, .currency])
        #expect(repaid(1, "all", "USD")?.payment.amount == 90_000)
        #expect(repaid(1, "all", "USD")?.marks == [.currency])
        #expect(repaid(1, "100", "RUB")?.payment.amount == 100)
        #expect(repaid(1, "100", "RUB")?.marks.isEmpty == true)
    }
    
    @Test func repaymentsAndLedgerEntriesFollowTheirParent() throws {
        let loan = Debt(name: "Loan", amount: 1000, currencyCode: "EUR")
        let flat = Asset(name: "Flat", currencyCode: "USD", category: .realEstate)
        var stored = snapshot()
        stored.debts = [loan]
        stored.assets = [flat]
        let filler = DraftFiller(snapshot: stored, maps: ContextMaps(debts: [1: loan.id], assets: [1: flat.id]))
        
        let repayment = try #require(filler.item(from: DraftFields(type: .repayment, amount: "100", currency: "GEL", date: "2026-12-01", debt: 1)))
        guard case .repayment(let payment) = repayment.record else { Issue.record("not a repayment"); return }
        #expect(payment.debtID == loan.id)
        #expect(payment.currencyCode == "EUR")
        #expect(payment.amount == 0)
        #expect(repayment.marks == [.amount, .currency])
        
        let rentIncome = try #require(filler.item(from: DraftFields(type: .ledgerEntry, amount: "700", code: "rent")))
        guard case .ledgerEntry(let entry) = rentIncome.record else { Issue.record("not an entry"); return }
        #expect(entry.assetID == flat.id)
        #expect(entry.kind == .income)
        #expect(entry.category == .rent)
        #expect(entry.currencyCode == "USD")
        #expect(rentIncome.marks.isEmpty)
        
        let fuel = try #require(filler.item(from: DraftFields(type: .ledgerEntry, amount: "50", code: "fuel", direction: "expense")))
        guard case .ledgerEntry(let fuelEntry) = fuel.record else { Issue.record("not an entry"); return }
        #expect(fuelEntry.category == .other)
        #expect(fuel.marks == [.category])
    }
    
    // MARK: - Decoration
    
    @Test func servicePresetsAndNamesAlreadyInTheList() throws {
        let entertainment = PaymentCategory(preset: .entertainment, kind: .subscription, sortOrder: 0)
        let netflix = Payment(name: "Netflix", amount: 10, currencyCode: "GEL", firstBillDate: Fixture.day("2026-01-05"))
        var stored = snapshot()
        stored.categories = [entertainment]
        stored.payments = [netflix]
        stored.plans = [IncomePlan(name: "Salary", currencyCode: "GEL")]
        stored.assets = [Asset(name: "Flat", currencyCode: "GEL")]
        let services = Catalog.services
        
        let subscription = try #require(decorated(DraftFields(type: .subscription, title: "netflix", amount: "12", cycle: "monthly"), in: stored, catalog: services))
        guard case .payment(let payment) = subscription.record else { Issue.record("not a payment"); return }
        #expect(payment.name == "Netflix")
        #expect(payment.website == "netflix.com")
        #expect(payment.categoryID == entertainment.id)
        #expect(subscription.duplicate == "Netflix")
        #expect(decorated(DraftFields(type: .regularIncome, title: "salary", amount: "100", cycle: "monthly"), in: stored, catalog: services)?.duplicate == "Salary")
        #expect(decorated(DraftFields(type: .asset, title: "Flat ", code: "realEstate"), in: stored, catalog: services)?.duplicate == "Flat")
        #expect(decorated(DraftFields(type: .asset, title: "Car", code: "vehicles"), in: stored, catalog: services)?.duplicate == nil)
    }
    
    @Test func aServiceNamedByEarTakesItsOfficialNameAndLook() throws {
        var stored = snapshot()
        stored.payments = [Payment(name: "Нетфликс", amount: 10, currencyCode: "GEL", firstBillDate: Fixture.day("2026-01-05"))]
        
        let draft = try #require(decorated(DraftFields(type: .subscription, title: "нетфликс", amount: "10", currency: "USD", cycle: "monthly"), in: stored, catalog: Catalog.services))
        guard case .payment(let payment) = draft.record else { Issue.record("not a payment"); return }
        
        #expect(payment.name == "Netflix")
        #expect(payment.icon == .logo("netflix"))
        #expect(payment.colorHex == "E50914")
        #expect(draft.duplicate == "Нетфликс")
    }
    
    @Test func aBillKeepsTheNameOfAPerson() throws {
        let draft = try #require(decorated(DraftFields(type: .bill, title: "Клод", amount: "800", cycle: "monthly"), in: snapshot(), catalog: Catalog.services))
        guard case .payment(let payment) = draft.record else { Issue.record("not a payment"); return }
        
        #expect(payment.name == "Клод")
        #expect(payment.icon == .letter)
        #expect(payment.website.isEmpty)
    }
    
    @Test func aDebtIsADuplicateOnlyOnItsOwnSide() {
        var stored = snapshot()
        stored.debts = [Debt(name: "Анна", kind: .lent, category: .personal, amount: 300, currencyCode: "GEL")]
        let duplicate: (String) -> String? = { direction in
            decorated(DraftFields(type: .debt, title: "анна", amount: "100", code: "personal", direction: direction), in: stored)?.duplicate
        }
        
        #expect(duplicate("lent") == "Анна")
        #expect(duplicate("borrowed") == nil)
    }
    
    @Test func spendsAndIncomesLikeARecordOrAnEarlierDraftAreMarked() throws {
        var stored = snapshot()
        stored.spends = [
            Spend(amount: 15, currencyCode: "GEL", day: Fixture.day("2026-12-08"), note: "Такси", createdAt: today),
            Spend(amount: 40, currencyCode: "GEL", day: Fixture.day("2026-12-09"), categoryID: taxi, note: "Bolt", createdAt: today)
        ]
        stored.chatDrafts = [DraftPayload(id: UUID(), type: .income, title: "Bonus", amount: 100, currency: "GEL", day: "2026-12-09")]
        let found: (DraftFields) -> String? = { fields in decorated(fields, in: stored)?.duplicate }
        
        #expect(found(DraftFields(type: .spend, title: "такси", amount: "15", date: "2026-12-09")) == "Такси")
        #expect(found(DraftFields(type: .spend, title: "Taxi", amount: "15", date: "2026-12-07", category: 1)) == nil)
        #expect(found(DraftFields(type: .spend, title: "такси", amount: "15", date: "2026-12-06")) == nil)
        #expect(found(DraftFields(type: .spend, title: "такси", amount: "16", date: "2026-12-08")) == nil)
        #expect(found(DraftFields(type: .spend, title: "Cab", amount: "40", date: "2026-12-08", category: 1)) == "Bolt")
        #expect(found(DraftFields(type: .spend, title: "Cab", amount: "40", currency: "USD", category: 1)) == nil)
        #expect(found(DraftFields(type: .income, title: "bonus", amount: "100")) == "Bonus")
        #expect(found(DraftFields(type: .spend, title: "Bonus", amount: "100")) == nil)
        
        let plain = try #require(decorated(DraftFields(type: .spend, title: "Кофе", amount: "4.50"), in: stored))
        let twin = try #require(decorated(DraftFields(type: .spend, title: "такси", amount: "15"), in: stored))
        let income = try #require(decorated(DraftFields(type: .income, title: "Gift", amount: "5"), in: stored))
        #expect(payload(plain).isPlainExpense)
        #expect(!payload(twin).isPlainExpense)
        #expect(!payload(income).isPlainExpense)
    }
    
    // MARK: - Codec
    
    @Test func payloadsTurnBackIntoTheSameRecords() throws {
        let flat = Asset(name: "Flat", currencyCode: "USD", category: .realEstate)
        let loan = Debt(name: "Loan", amount: 1000, currencyCode: "EUR")
        var stored = snapshot(goals: [trip])
        stored.assets = [flat]
        stored.debts = [loan]
        let filler = DraftFiller(snapshot: stored, maps: ContextMaps(categories: maps.categories, goals: [1: trip.id], debts: [1: loan.id], assets: [1: flat.id]))
        let records = [
            DraftFields(type: .spend, title: "Taxi", amount: "15", date: "2026-12-08", category: 1),
            DraftFields(type: .income, title: "Bonus", amount: "100", currency: "USD", category: 3),
            DraftFields(type: .subscription, title: "Music", note: "Family", amount: "4.99", currency: "EUR", date: "2026-12-20", endDate: "2027-12-20", cycle: "monthly", category: 4, reminder: "one_day"),
            DraftFields(type: .regularIncome, title: "Salary", note: "Main job", amount: "3000", date: "2026-12-25", cycle: "monthly", category: 3),
            DraftFields(type: .newGoal, title: "Laptop", amount: "2000", saved: "300", deadline: "2027-06-01"),
            DraftFields(type: .goalDeposit, note: "From bonus", amount: "100", date: "2026-12-08", goal: 1),
            DraftFields(type: .debt, title: "Friend", amount: "300", saved: "100", dueDate: "2027-01-01", code: "personal", direction: "borrowed"),
            DraftFields(type: .debt, title: "Landlord", amount: "700", code: "deposit", direction: "lent"),
            DraftFields(type: .repayment, note: "December", amount: "50", date: "2026-12-05", debt: 1),
            DraftFields(type: .asset, title: "Car", amount: "9000", code: "vehicles"),
            DraftFields(type: .ledgerEntry, note: "Tenant", amount: "700", date: "2026-12-01", code: "rent", asset: 1, direction: "income"),
            DraftFields(type: .category, title: "Pets", code: "one_time")
        ]
        
        for fields in records {
            let item = try #require(filler.item(from: fields))
            #expect(DraftCodec.record(payload(item), lists: stored.lists) == item.record, "\(fields.type)")
        }
    }
    
    @Test func aRepaymentOfADebtInAnotherCurrencyStartsWithoutItsAmount() {
        let loan = Debt(name: "Loan", amount: 90_000, currencyCode: "RUB")
        var stored = snapshot()
        stored.debts = [loan]
        let amount: (String) -> Decimal? = { currency in
            let draft = DraftPayload(id: UUID(), type: .repayment, amount: 50, currency: currency, day: "2026-12-05", debtID: loan.id)
            guard case .repayment(let payment)? = DraftCodec.record(draft, lists: stored.lists) else { return nil }
            return payment.currencyCode == "RUB" ? payment.amount : nil
        }
        
        #expect(["EUR", "RUB", ""].map { amount($0) } == [0, 50, 50])
    }
    
    // MARK: - Proposals
    
    @Test func anEmptyProposalChangesNoRecord() {
        let empty = DraftPayload(id: UUID(), type: .spend)
        let flat = Asset(name: "Flat", amount: 100, currencyCode: "USD", note: "City", createdAt: today)
        let loan = Debt(name: "Loan", category: .card, amount: 100, currencyCode: "USD", dueDate: today, note: "Bank", createdAt: today)
        let spend = Fixture.record(.spending, note: "Taxi", categoryID: taxi)
        let netflix = Fixture.payment(last: "2027-01-15")
        let plan = Fixture.plan()
        let move = GoalMove(goalID: trip.id, amount: 100, currencyCode: "EUR", note: "Part")
        let repayment = DebtPayment(debtID: loan.id, amount: 40, currencyCode: "USD", note: "December")
        let rent = Fixture.entry(.income, 500, category: .rent, assetID: flat.id)
        
        #expect(empty.applied(to: spend) == spend)
        #expect(empty.applied(to: netflix) == netflix)
        #expect(empty.applied(to: plan) == plan)
        #expect(empty.applied(to: trip) == trip)
        #expect(empty.applied(to: move) == move)
        #expect(empty.applied(to: loan) == loan)
        #expect(empty.applied(to: repayment) == repayment)
        #expect(empty.applied(to: flat) == flat)
        #expect(empty.applied(to: rent) == rent)
    }
    
    @Test func aProposalFillsTheFieldsOfItsKind() {
        let filled = DraftPayload(
            id: UUID(),
            type: .spend,
            title: "New",
            note: "Text",
            amount: 250,
            currency: "USD",
            day: "2026-12-05",
            endDay: "2027-12-05",
            deadline: "2027-06-30",
            dueDay: "2027-02-28",
            cycle: .yearly,
            categoryID: rent,
            reminder: .oneDay
        )
        let spend = filled.applied(to: Fixture.record(.spending))
        let payment = filled.applied(to: Fixture.payment())
        let plan = filled.applied(to: Fixture.plan())
        let goal = filled.applied(to: trip)
        let move = filled.applied(to: GoalMove(goalID: trip.id, amount: 100, currencyCode: "EUR"))
        let debt = filled.applied(to: Debt(name: "Loan", amount: 100, currencyCode: "EUR"))
        let repayment = filled.applied(to: DebtPayment(debtID: debt.id, amount: 40, currencyCode: "EUR"))
        let day = Fixture.day("2026-12-05")
        
        #expect([spend.note, payment.name, plan.name, goal.name, debt.name] == ["New", "New", "New", "New", "New"])
        #expect([payment.purpose, plan.note, goal.note, move.note, debt.note, repayment.note] == ["Text", "Text", "Text", "Text", "Text", "Text"])
        #expect([spend.amount, payment.amount, plan.amount, goal.target, move.amount, debt.amount, repayment.amount].allSatisfy { $0 == Decimal(250) })
        #expect([spend.currencyCode, payment.currencyCode, plan.currencyCode, goal.currencyCode, move.currencyCode, debt.currencyCode].allSatisfy { $0 == "USD" })
        #expect(repayment.currencyCode == "EUR")
        #expect([spend.day, payment.firstBillDate, plan.firstDate, move.day, repayment.day].allSatisfy { $0 == day })
        #expect(payment.lastBillDate == Fixture.day("2027-12-05"))
        #expect(goal.deadline == Fixture.day("2027-06-30"))
        #expect(debt.dueDate == Fixture.day("2027-02-28"))
        #expect([payment.cycle, plan.cycle] == [.yearly, .yearly])
        #expect([spend.categoryID, payment.categoryID, plan.categoryID] == [rent, rent, rent])
        #expect(payment.reminder == .oneDay)
    }
    
    @Test func aClearedFieldIsEmptiedUnlessItGetsANewValue() {
        var netflix = Fixture.payment(last: "2027-01-15")
        netflix.purpose = "Family"
        netflix.categoryID = streaming
        let empty = DraftPayload(id: UUID(), type: .subscription, clears: [.note, .amount, .category, .endDate])
        let filled = DraftPayload(id: UUID(), type: .subscription, note: "Work", amount: 5, endDay: "2028-01-15", categoryID: rent, clears: empty.clears)
        let emptied = empty.applied(to: netflix)
        let changed = filled.applied(to: netflix)
        
        #expect(emptied.name == netflix.name)
        #expect(emptied.purpose.isEmpty)
        #expect([emptied.amount, changed.amount] == [nil, 5])
        #expect([emptied.lastBillDate, changed.lastBillDate] == [nil, Fixture.day("2028-01-15")])
        #expect([emptied.categoryID, changed.categoryID] == [nil, rent])
        #expect(changed.purpose == "Work")
    }
    
    @Test func aCodeSetsTheKindOfADebtAnAssetOrALedgerEntry() {
        let debt = DraftPayload(id: UUID(), type: .debt, code: "mortgage").applied(to: Debt(name: "Loan", currencyCode: "USD"))
        let asset = DraftPayload(id: UUID(), type: .asset, amount: 9_000, currency: "EUR", code: "vehicles").applied(to: Asset(name: "Car", currencyCode: "USD"))
        let entry = DraftPayload(id: UUID(), type: .ledgerEntry, amount: 700, day: "2026-12-05", code: "rent", direction: .income)
            .applied(to: Fixture.entry(.expense, 100, category: .repairs))
        let unknown = DraftPayload(id: UUID(), type: .debt, code: "yacht").applied(to: debt)
        
        #expect(debt.category == .mortgage)
        #expect(unknown.category == .mortgage)
        #expect(asset.category == .vehicles)
        #expect(asset.amount == 9_000)
        #expect(asset.currencyCode == "EUR")
        #expect(entry.category == .rent)
        #expect(entry.kind == .income)
        #expect(entry.amount == 700)
        #expect(entry.day == Fixture.day("2026-12-05"))
    }
    
    @Test func aSideMovesADebtAndKeepsOnlyACategoryThatFits() {
        let loan = Debt(name: "Анна", category: .loan, amount: 300, currencyCode: "GEL")
        let friend = Debt(name: "Иван", category: .personal, amount: 300, currencyCode: "GEL")
        let lent = DraftPayload(id: UUID(), type: .debt, direction: .lent)
        let deposit = DraftPayload(id: UUID(), type: .debt, code: "deposit", direction: .lent)
        
        #expect([lent, deposit].map { $0.applied(to: loan).kind } == [.lent, .lent])
        #expect([lent, deposit].map { $0.applied(to: loan).category } == [.other, .deposit])
        #expect(lent.applied(to: friend).category == .personal)
        #expect(DraftPayload(id: UUID(), type: .debt, code: "deposit").applied(to: friend).category == .other)
    }
    
    // MARK: - Contract
    
    @Test func unsureFieldsMapToTheFormMarks() {
        #expect(AIField(.title, in: .spend) == .note)
        #expect([DraftField.date, .endDate, .deadline, .dueDate].allSatisfy { AIField($0, in: .debt) == .date })
        #expect(AIField(.goal, in: .goalDeposit) == .goal)
        #expect(AIField(.cycle, in: .bill) == .cycle)
        #expect([DraftType.debt, .repayment, .ledgerEntry].map { AIField(.direction, in: $0) } == [.debtKind, .debt, .category])
        #expect([DraftType.repayment, .debt].map { AIField(.debt, in: $0) } == [.debt, nil])
        #expect(AIField(.reminder, in: .bill) == nil)
        #expect(AIField(scanKey: "total") == .amount)
        #expect(AIField(scanKey: "merchant") == .note)
        #expect(DraftFiller(snapshot: snapshot(), maps: maps).marks(of: DraftFields(unsure: [.code, .dueDate, .saved, .note, .reminder])) == [.category, .date, .amount, .note])
        #expect(DraftFiller(snapshot: snapshot(), maps: maps).marks(of: DraftFields(type: .debt, unsure: [.direction])) == [.debtKind])
    }
    
    @Test func balanceIsOnlyAnEditProposal() throws {
        let proposal = DraftPayload(id: UUID(), type: .balance, amount: 50_000, currency: "GEL")
        let json = #"{"op":"add","records":[{"type":"balance","amount":"500"},{"type":"spend","title":"Кофе","amount":"4.50"}]}"#
        let op = try JSONDecoder().decode(AssistantOp.self, from: Data(json.utf8))
        
        #expect(!proposal.isPlainExpense)
        #expect(DraftCodec.record(proposal, lists: snapshot().lists) == nil)
        #expect(op.records == [DraftFields(type: .spend, title: "Кофе", amount: "4.50")])
    }
    
    @Test func aRetryWithANewIDKeepsTheRest() throws {
        let context = AIContext(language: "ru", today: "2026-12-09", categories: [AICategory(i: 0, name: "Такси", kind: "one_time")])
        let request = AIRequest(v: 1, task: "chat", callID: UUID().uuidString.lowercased(), context: context, input: AIInput(text: "такси 500"))
        let again = request.withNewCallID()
        
        #expect(again.callID != request.callID)
        #expect(again.callID == again.callID.lowercased())
        #expect(again.context == request.context)
        #expect(again.input.text == "такси 500")
    }
    
    // MARK: - Helpers
    
    private func snapshot(goals: [Goal] = []) -> AssistantSnapshot {
        var snapshot = AssistantSnapshot.reading(today: today, categories: categories, goals: goals)
        snapshot.entryCode = "GEL"
        snapshot.knownCodes = ["GEL", "USD", "EUR", "RUB"]
        return snapshot
    }
    
    private func item(_ fields: DraftFields, goals: [Goal] = []) -> DraftItem? {
        DraftFiller(snapshot: snapshot(goals: goals), maps: maps).item(from: fields)
    }
    
    private func payload(_ item: DraftItem) -> DraftPayload {
        DraftCodec.payload(item, calendar: Fixture.calendar)
    }
    
    private func decorated(_ fields: DraftFields, in snapshot: AssistantSnapshot, catalog: ServiceCatalog = ServiceCatalog(url: nil)) -> DraftItem? {
        DraftFiller(snapshot: snapshot, maps: maps).item(from: fields).map { DraftDecorator(snapshot: snapshot, catalog: catalog).decorated($0) }
    }
}
