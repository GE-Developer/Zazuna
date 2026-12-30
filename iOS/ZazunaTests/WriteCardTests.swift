//
//  WriteCardTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
@Suite(.timeLimit(.minutes(5)))
struct WriteCardTests {
    private let armed = Usage.now.addingTimeInterval(-1)
    
    // MARK: - One tap
    
    @Test func aStalePauseNeverResumesAndTellsItsOwnTapFromAnEarlierOne() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let card = ActionCard(action: .pause, rows: [WriteTarget(ref: .payment(netflix.id))])
        let first = try post(.action(card), in: usage)
        let second = try post(.action(card), in: usage)
        
        #expect(tap(.row(0), first, with: writer, in: usage) == .done)
        #expect(tap(.row(0), second, with: writer, in: usage) == .already)
        #expect(usage.payments.payment(id: netflix.id)?.isArchived == true)
        
        let marked = try #require(try await storedPayload(of: first, in: usage))
        guard case .action(let done) = marked else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(usage.run { writer.states(of: done) } == [.done])
        #expect(usage.run { writer.states(of: card) } == [.already])
        
        #expect(usage.run { PaymentActions().toggleActivity(of: netflix) })
        #expect(tap(.row(0), copy(of: first, with: marked), with: writer, in: usage) == .already)
        #expect(usage.payments.payment(id: netflix.id)?.isArchived == false)
    }
    
    @Test func addAndRepeatWriteOnceWithTheCardsOwnIDs() throws {
        let usage = try Usage()
        let phone = makeWriter(usage)
        let tablet = makeWriter(usage)
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let taxi = DraftPayload(id: UUID(), type: .spend, title: "Такси", amount: 15, currency: "RUB", day: "2026-11-27")
        let copyID = UUID()
        let drafts = try post(.drafts(DraftsCard(drafts: [taxi])), in: usage)
        let repeats = try post(.action(ActionCard(action: .repeatToday, rows: [WriteTarget(ref: .spend(lunch.id), createID: copyID)])), in: usage)
        
        #expect(tap(.row(0), drafts, with: phone, in: usage) == .done)
        #expect(tap(.row(0), drafts, with: tablet, in: usage) == .already)
        #expect(tap(.row(0), repeats, with: phone, in: usage) == .done)
        #expect(tap(.row(0), repeats, with: tablet, in: usage) == .already)
        #expect(usage.spends.allSpends().count == 3)
        #expect(usage.spends.spend(id: taxi.id)?.amount == 15)
        #expect(usage.spends.spend(id: copyID)?.day == Usage.today)
    }
    
    @Test func aDoneCreateNeverComesBackAfterItWasDeleted() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let taxi = DraftPayload(id: UUID(), type: .spend, title: "Такси", amount: 15, currency: "RUB", day: "2026-11-27")
        let drafts = try post(.drafts(DraftsCard(drafts: [taxi])), in: usage)
        
        #expect(tap(.row(0), drafts, with: writer, in: usage) == .done)
        
        let marked = try #require(try await storedPayload(of: drafts, in: usage))
        #expect(marked == .drafts(DraftsCard(drafts: [taxi.markedDone])))
        
        let added = try #require(usage.spends.spend(id: taxi.id))
        #expect(usage.run { SpendActions().delete(SpendItemFactory().item(for: added)) })
        #expect(tap(.row(0), copy(of: drafts, with: marked), with: writer, in: usage) == .gone)
        #expect(usage.spends.spend(id: taxi.id) == nil)
    }
    
    @Test func addingSeveralPlainExpensesSavesThemTogetherAndLeavesTheRest() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let coffee = DraftPayload(id: UUID(), type: .spend, title: "Кофе", amount: 5, currency: "USD", day: "2026-11-28")
        let taxi = DraftPayload(id: UUID(), type: .spend, title: "Такси", amount: 300, currency: "RUB", day: "2026-11-28")
        let salary = DraftPayload(id: UUID(), type: .income, title: "Зарплата", amount: 90_000, currency: "RUB", day: "2026-11-28")
        let drafts = try post(.drafts(DraftsCard(drafts: [coffee, taxi, salary])), in: usage)
        
        #expect(tap(.all, drafts, with: writer, in: usage) == .done)
        #expect(usage.spends.spend(id: coffee.id)?.baseAmount == 450)
        #expect(usage.spends.spend(id: taxi.id) != nil)
        #expect(usage.incomes.spend(id: salary.id) == nil)
        
        guard case .drafts(let marked)? = try await storedPayload(of: drafts, in: usage) else {
            Issue.record("The card stays a drafts card")
            return
        }
        #expect(marked.drafts.map { $0.done } == [true, true, false])
        
        guard case .form(let request) = tap(.row(2), drafts, with: writer, in: usage), case .spend(let income, nil, let marks) = request.form else {
            Issue.record("An income opens its form")
            return
        }
        #expect(income.id == salary.id)
        #expect(income.kind == .income)
        #expect(marks.isEmpty)
        #expect(request.target == .income(salary.id))
    }
    
    @Test func aCategoryIsAddedAndRenamedInOneTap() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let draft = DraftPayload(id: UUID(), type: .category, title: "Кофейни", code: CategoryKind.spending.rawValue)
        let drafts = try post(.drafts(DraftsCard(drafts: [draft])), in: usage)
        
        #expect(tap(.row(0), drafts, with: writer, in: usage) == .done)
        #expect(tap(.row(0), drafts, with: makeWriter(usage), in: usage) == .already)
        
        let added = try #require(usage.categories.categories(of: .spending).first { $0.title == "Кофейни" })
        let rename = ChangeCard(target: .category(added.id), proposal: DraftPayload(id: added.id, type: .category, title: "Кофе"))
        let change = try post(.change(rename), in: usage)
        
        #expect(tap(.row(0), change, with: writer, in: usage) == .done)
        #expect(usage.categories.category(id: added.id)?.title == "Кофе")
        #expect(try await storedPayload(of: change, in: usage) == .change(rename.markedDone))
    }
    
    @Test func theBalanceSettingSwitchesOnAndOpensTheCorrection() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage) { key, value in
            usage.balanceSettings.choose(value == "on")
            return key == .balance
        }
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        usage.balanceSettings.choose(false)
        let card = ChangeCard(setting: .balance, value: "on")
        let change = try post(.change(card), in: usage)
        
        guard case .form(let request) = tap(.row(0), change, with: writer, in: usage), case .balance(let draft, _) = request.form else {
            Issue.record("Switching the balance on opens the correction")
            return
        }
        #expect(usage.balanceSettings.isOn)
        #expect(draft.record == nil)
        #expect(!draft.isStart)
        #expect(try await storedPayload(of: change, in: usage) == .change(card.markedDone))
        
        let again = try post(.change(card), in: usage)
        #expect(tap(.row(0), again, with: writer, in: usage) == .already)
    }
    
    @Test func turnOnFromAShowCardSwitchesTheBalanceOnThenOpensTheCorrection() throws {
        let usage = try Usage()
        let writer = makeWriter(usage) { key, value in
            usage.balanceSettings.choose(value == "on")
            return key == .balance
        }
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        usage.balanceSettings.choose(false)
        let show = try post(.show(ShowCard(type: .balance, day: "2026-11-28", isBalanceOff: true)), in: usage)
        
        guard case .form(let request) = tap(.turnOnBalance, show, with: writer, in: usage), case .balance(let draft, let marks) = request.form else {
            Issue.record("Turn On opens the correction")
            return
        }
        #expect(usage.balanceSettings.isOn)
        #expect(draft.record == nil)
        #expect(marks.isEmpty)
        #expect(request.target == .balanceRecord(draft.id))
        #expect(tap(.turnOnBalance, show, with: writer, in: usage) == .already)
    }
    
    @Test func aGoalIsChosenForAMoveOrANewOneIsOffered() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let car = Goal(name: "Машина", currencyCode: "RUB", target: 1_000_000)
        try usage.goals.save(car)
        let deposit = DraftPayload(id: UUID(), type: .goalDeposit, amount: 5_000, currency: "RUB", day: "2026-11-28", needsGoal: true)
        let drafts = try post(.drafts(DraftsCard(drafts: [deposit])), in: usage)
        
        #expect(tap(.row(0), drafts, with: writer, in: usage) == .ignored)
        guard case .form(let request) = tap(.goal(row: 0, goalID: nil), drafts, with: writer, in: usage), case .goal(let goal, nil, let marks) = request.form else {
            Issue.record("New Goal opens the goal form")
            return
        }
        #expect(goal.currencyCode == "RUB")
        #expect(marks.isEmpty)
        #expect(request.target == nil)
        #expect(tap(.goal(row: 0, goalID: car.id), drafts, with: writer, in: usage) == .updated)
        
        let chosen = try #require(try await storedPayload(of: drafts, in: usage))
        guard case .drafts(let card) = chosen else {
            Issue.record("The card stays a drafts card")
            return
        }
        #expect(card.drafts[0].goalID == car.id)
        #expect(!card.drafts[0].needsGoal)
        
        guard case .form(let moveRequest) = tap(.row(0), copy(of: drafts, with: chosen), with: writer, in: usage), case .goalMove(let move, nil, _) = moveRequest.form else {
            Issue.record("A move with its goal opens its form")
            return
        }
        #expect(move.goalID == car.id)
        #expect(move.amount == 5_000)
        #expect(moveRequest.target == .goalMove(deposit.id))
    }
    
    // MARK: - Income
    
    @Test func receiveChecksTheDayAndFollowsTheOutcome() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        let bonus = Fixture.plan("Премия", amount: nil, first: "2026-09-10", order: 1)
        try usage.plans.save(salary)
        try usage.plans.save(bonus)
        let card = ActionCard(action: .receive, rows: [
            WriteTarget(ref: .expected(plan: salary.id, day: "2026-11-05")),
            WriteTarget(ref: .expected(plan: bonus.id, day: "2026-11-10")),
            WriteTarget(ref: .expected(plan: salary.id, day: "2026-11-06"))
        ])
        let message = try post(.action(card), in: usage)
        let bonusID = UUID.receipt(plan: bonus.id, day: "2026-11-10")
        
        #expect(tap(.row(0), message, with: writer, in: usage) == .done)
        #expect(usage.incomes.spend(id: .receipt(plan: salary.id, day: "2026-11-05"))?.amount == 90_000)
        #expect(tap(.row(0), message, with: makeWriter(usage), in: usage) == .already)
        
        let received = copy(of: message, with: try #require(try await storedPayload(of: message, in: usage)))
        #expect(tap(.row(2), received, with: writer, in: usage) == .gone)
        
        guard case .form(let request) = tap(.row(1), received, with: writer, in: usage), case .spend(var receipt, nil, let marks) = request.form else {
            Issue.record("A plan without an amount opens the receipt")
            return
        }
        #expect(receipt.id == bonusID)
        #expect(marks.isEmpty)
        #expect(usage.router.spendForm == nil)
        #expect(!usage.run { writer.formClosed(request, isSaved: false) })
        
        receipt.amount = 7_000
        try usage.incomes.save(receipt)
        #expect(usage.run { writer.formClosed(request, isSaved: true) })
        
        guard case .action(let marked)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(marked.rows.map { $0.done } == [true, true, false])
    }
    
    @Test func aReceiptGetsTheNamedDayAndKeepsThePlannedOne() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-10")
        let bonus = Fixture.plan("Премия", amount: 5_000, first: "2026-09-10", order: 1)
        let rent = Fixture.plan("Аренда", amount: nil, first: "2026-09-10", order: 2)
        for plan in [salary, bonus, rent] {
            try usage.plans.save(plan)
        }
        let receipt: (IncomePlan) -> Spend? = { usage.incomes.spend(id: .receipt(plan: $0.id, day: "2026-11-10")) }
        let card: (IncomePlan, String) throws -> AssistantMessage = { plan, day in
            try post(.action(ActionCard(action: .receive, rows: [WriteTarget(ref: .expected(plan: plan.id, day: "2026-11-10"))], day: day)), in: usage)
        }
        let past = try card(salary, "2026-11-12")
        let again = try card(salary, "2026-11-12")
        let future = try card(bonus, "2026-12-03")
        let open = try card(rent, "2026-11-12")
        
        #expect(tap(.row(0), past, with: writer, in: usage) == .done)
        #expect(receipt(salary)?.day == Fixture.day("2026-11-12"))
        #expect(receipt(salary)?.planDay == "2026-11-10")
        #expect(tap(.row(0), future, with: writer, in: usage) == .done)
        #expect(receipt(bonus)?.day == Usage.today)
        #expect(tap(.row(0), again, with: writer, in: usage) == .already)
        
        guard case .form(let request) = tap(.row(0), open, with: writer, in: usage), case .spend(let start, nil, _) = request.form else {
            Issue.record("A plan without an amount opens the receipt")
            return
        }
        #expect(start.day == Fixture.day("2026-11-12"))
        #expect(start.planDay == "2026-11-10")
    }
    
    @Test func aNamedAmountOpensTheReceiptInsteadOfReceivingThePlannedOne() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.plans.save(salary)
        let row = WriteTarget(ref: .expected(plan: salary.id, day: "2026-11-05"))
        let named = try post(.action(ActionCard(action: .receive, rows: [row], amount: 85_000)), in: usage)
        let dollars = try post(.action(ActionCard(action: .receive, rows: [row], amount: 950, currencyCode: "USD")), in: usage)
        
        guard case .form(let request) = tap(.row(0), named, with: writer, in: usage), case .spend(let receipt, nil, let marks) = request.form else {
            Issue.record("A named amount opens the receipt")
            return
        }
        #expect(receipt.amount == 85_000)
        #expect(receipt.currencyCode == "RUB")
        #expect(receipt.planAmount == 90_000)
        #expect(marks == [.amount])
        #expect(usage.incomes.spend(id: receipt.id) == nil)
        
        guard case .form(let other) = tap(.row(0), dollars, with: writer, in: usage), case .spend(let paid, nil, _) = other.form else {
            Issue.record("A named currency opens the receipt")
            return
        }
        #expect(paid.amount == 950)
        #expect(paid.currencyCode == "USD")
    }
    
    @Test func deletingAReceiptKeepsThePlanAndTheDayIsExpectedAgain() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.plans.save(salary)
        #expect(usage.run { IncomePlanActions().receive(ExpectedIncome(plan: salary, date: Fixture.day("2026-11-05"))) })
        let receiptID = UUID.receipt(plan: salary.id, day: "2026-11-05")
        let message = try post(.deletion(DeletionCard(type: .income, rows: [WriteTarget(ref: .income(receiptID))])), in: usage)
        
        guard case .confirm(let pending) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("A receipt is deleted after the alert")
            return
        }
        #expect(await usage.run { await writer.confirm(pending) })
        #expect(usage.incomes.spend(id: receiptID) == nil)
        #expect(usage.plans.plan(id: salary.id) != nil)
        
        let expected = IncomeScheduleCalculator(calendar: Fixture.calendar).expected(of: [salary], received: usage.incomes.spends(ofPlan: salary.id), today: Usage.now)
        #expect(expected.contains { $0.day == "2026-11-05" })
    }
    
    // MARK: - Edits
    
    @Test func anEditIsDoneOnceTheFormChangedTheRecordEvenWithOtherValues() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let before = try #require(usage.spends.spend(id: lunch.id))
        let card = ChangeCard(target: .spend(lunch.id), proposal: DraftPayload(id: lunch.id, type: .spend, amount: 300, marks: [.amount]))
        let message = try post(.change(card), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .spend(let start, let original, let marks) = request.form else {
            Issue.record("An edit opens the stored record's form")
            return
        }
        #expect(start.amount == 300)
        #expect(start.note == "Обед")
        #expect(start.id == lunch.id)
        #expect(original == before)
        #expect(marks == [.amount])
        #expect(!usage.run { writer.formClosed(request, isSaved: false) })
        
        var saved = start
        saved.amount = 280
        try usage.spends.save(saved)
        
        #expect(usage.run { writer.formClosed(request, isSaved: true) })
        #expect(try await storedPayload(of: message, in: usage) == .change(card.markedDone))
    }
    
    @Test func anEditCancelledWhileASyncChangedTheRecordStaysOpen() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let card = ChangeCard(target: .spend(lunch.id), proposal: DraftPayload(id: lunch.id, type: .spend, amount: 300))
        let message = try post(.change(card), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("An edit opens the stored record's form")
            return
        }
        var synced = lunch
        synced.amount = 270
        try usage.spends.save(synced)
        
        #expect(!usage.run { writer.formClosed(request, isSaved: false) })
        #expect(try await storedPayload(of: message, in: usage) == .change(card))
        
        try usage.spends.delete(synced)
        #expect(!usage.run { writer.formClosed(request, isSaved: true) })
    }
    
    @Test func anEditStartsFromTheStoredRecordWithOnlyTheProposedFields() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let stored = try #require(usage.payments.payment(id: netflix.id))
        let proposal = DraftPayload(id: netflix.id, type: .subscription, title: "Netflix Premium", amount: 999)
        let message = try post(.change(ChangeCard(target: .payment(netflix.id), proposal: proposal)), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .payment(let start, let original, let isNew, _) = request.form else {
            Issue.record("A payment edit opens the payment form")
            return
        }
        var expected = stored
        expected.name = "Netflix Premium"
        expected.amount = 999
        #expect(start == expected)
        #expect(original == stored)
        #expect(!isNew)
    }
    
    @Test func anAmountIsEditedInTheCurrencyOfItsCard() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 10, first: "2026-10-05")
        let stored = try #require(usage.payments.payment(id: netflix.id))
        let edit = AssistantOp(kind: .edit, type: "subscription", ref: 1, fields: DraftFields(amount: "15"))
        let cards = EditTool().run(edit, maps: ContextMaps(payments: [1: netflix.id]), snapshot: .reading(payments: [stored])).cards
        let message = try post(try #require(cards.first), in: usage)
        var moved = stored
        moved.currencyCode = "EUR"
        try usage.payments.save(moved)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .payment(let start, _, _, _) = request.form else {
            Issue.record("A payment edit opens the payment form")
            return
        }
        #expect(start.amount == 15)
        #expect(start.currencyCode == "RUB")
    }
    
    @Test func aReceiptEditKeepsItsPlanFields() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.plans.save(salary)
        #expect(usage.run { IncomePlanActions().receive(ExpectedIncome(plan: salary, date: Fixture.day("2026-11-05"))) })
        let receiptID = UUID.receipt(plan: salary.id, day: "2026-11-05")
        let proposal = DraftPayload(id: receiptID, type: .income, amount: 85_000)
        let message = try post(.change(ChangeCard(target: .income(receiptID), proposal: proposal)), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .spend(let start, let original, _) = request.form else {
            Issue.record("A receipt edit opens the income form")
            return
        }
        #expect(start.amount == 85_000)
        #expect(start.planID == salary.id)
        #expect(start.planDay == "2026-11-05")
        #expect(start.planAmount == 90_000)
        #expect(original?.id == receiptID)
    }
    
    @Test func aChargeEditOpensThePaidAmountFromTheStoredMark() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        try usage.payments.setPaidAmount(820, on: Fixture.day("2026-11-05"), of: netflix.id)
        let paid = try #require(usage.payments.payment(id: netflix.id))
        let proposal = DraftPayload(id: .charge(payment: netflix.id, day: "2026-11-05"), type: .subscription, amount: 850)
        let message = try post(.change(ChangeCard(target: .charge(payment: netflix.id, day: "2026-11-05"), proposal: proposal)), in: usage)
        let unpaid = DraftPayload(id: .charge(payment: netflix.id, day: "2026-10-05"), type: .subscription, amount: 850)
        let unmarked = try post(.change(ChangeCard(target: .charge(payment: netflix.id, day: "2026-10-05"), proposal: unpaid)), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("A charge edit opens the paid amount")
            return
        }
        #expect(request.form == .paidAmount(paid, date: Fixture.day("2026-11-05"), amount: 850))
        #expect(!usage.run { writer.formClosed(request, isSaved: false) })
        
        try usage.payments.setPaidAmount(850, on: Fixture.day("2026-11-05"), of: netflix.id)
        #expect(usage.run { writer.formClosed(request, isSaved: true) })
        #expect(tap(.row(0), unmarked, with: writer, in: usage) == .gone)
    }
    
    @Test func aRepaymentEditInAnotherCurrencyStartsFromTheStoredAmount() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let loan = Debt(name: "Кредит", amount: 1_000, currencyCode: "USD")
        try usage.debts.save(loan)
        let repayment = DebtPayment(debtID: loan.id, amount: 40, currencyCode: "USD", day: Fixture.day("2026-11-05"))
        try usage.debts.save(repayment)
        let stored = try #require(usage.debts.payment(id: repayment.id))
        let fields = DraftFields(amount: "50", currency: "EUR", date: "2026-11-06")
        let maps = ContextMaps(debts: [1: loan.id])
        let snapshot = AssistantSnapshot.reading(debts: [loan], debtPayments: [loan.id: [stored]])
        let cards = EditTool().run(AssistantOp(kind: .edit, type: "repayment", ref: 1, fields: fields), maps: maps, snapshot: snapshot).cards
        let message = try post(try #require(cards.first), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .repayment(let start, let marks) = request.form else {
            Issue.record("A repayment edit opens its form")
            return
        }
        #expect(start.amount == 40)
        #expect(start.currencyCode == "USD")
        #expect(start.day == Fixture.day("2026-11-06"))
        #expect(marks == [.currency])
    }
    
    @Test func aDebtMovedToTheOtherSideKeepsItsRepayments() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let anna = try usage.debt("Анна", 1_000, repaid: 400)
        let card = ChangeCard(target: .debt(anna.id), proposal: DraftPayload(id: anna.id, type: .debt, direction: .lent, marks: [.category]))
        let message = try post(.change(card), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .debt(let start, let saved, let marks) = request.form else {
            Issue.record("A change of the side opens the debt's form")
            return
        }
        #expect(start.kind == .lent)
        #expect(start.category == .other)
        #expect(saved == nil)
        #expect(marks == [.category])
        
        let repayments = usage.debts.payments(of: anna.id)
        try usage.debts.save(start)
        
        #expect(usage.debts.debt(id: anna.id)?.kind == .lent)
        #expect(repayments.map(\.amount) == [400])
        #expect(usage.debts.payments(of: anna.id) == repayments)
        #expect(usage.run { writer.formClosed(request, isSaved: true) })
        #expect(try await storedPayload(of: message, in: usage) == .change(card.markedDone))
    }
    
    @Test func aRepaidDebtIsEditedInItsOwnCurrency() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let repaid = try usage.debt("Банк", 1_000, repaid: 400, minutesAgo: 1)
        let untouched = try usage.debt("Анна", 1_000)
        let start: (Debt) throws -> Debt? = { debt in
            let proposal = DraftPayload(id: debt.id, type: .debt, title: "Кредит", amount: 500, currency: "USD")
            let message = try post(.change(ChangeCard(target: .debt(debt.id), proposal: proposal)), in: usage)
            guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .debt(let start, _, _) = request.form else { return nil }
            return start
        }
        let kept = try start(repaid)
        let changed = try start(untouched)
        
        #expect(kept?.name == "Кредит")
        #expect(kept?.amount == 1_000)
        #expect(kept?.currencyCode == "RUB")
        #expect(changed?.amount == 500)
        #expect(changed?.currencyCode == "USD")
    }
    
    @Test func aBalanceRecordEditStartsFromItsOwnDraft() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        let proposal = DraftPayload(id: start.id, type: .balance, amount: 52_000)
        let message = try post(.change(ChangeCard(target: .balanceRecord(start.id), proposal: proposal)), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .balance(let draft, _) = request.form else {
            Issue.record("A balance edit opens the balance form")
            return
        }
        #expect(draft.id == start.id)
        #expect(draft.record?.id == start.id)
        #expect(draft.isStart)
        #expect(draft.amount == 52_000)
        #expect(draft.currencyCode == "RUB")
    }
    
    // MARK: - Actions
    
    @Test func aMarkIsAlwaysInThePaymentsCurrency() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let row = WriteTarget(ref: .charge(payment: netflix.id, day: "2026-11-05"))
        let cases: [(code: String?, amount: Decimal?)] = [(nil, 10), ("RUB", 10), ("USD", nil)]
        
        for item in cases {
            let message = try post(.action(ActionCard(action: .markPaid, rows: [row], amount: 10, currencyCode: item.code)), in: usage)
            guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .paidAmount(_, let date, let amount) = request.form else {
                Issue.record("Mark as Paid opens the paid amount")
                continue
            }
            #expect(date == Fixture.day("2026-11-05"))
            #expect(amount == item.amount)
        }
    }
    
    @Test func aPaidChargeIsNeverOverwrittenWithoutTheForm() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let row = WriteTarget(ref: .charge(payment: netflix.id, day: "2026-11-05"))
        let messages = try [nil, 950, 700].map { try post(.action(ActionCard(action: .markPaid, rows: [row], amount: $0)), in: usage) }
        try usage.payments.setPaidAmount(950, on: Fixture.day("2026-11-05"), of: netflix.id)
        
        #expect(tap(.row(0), messages[0], with: writer, in: usage) == .already)
        #expect(tap(.row(0), messages[1], with: writer, in: usage) == .already)
        
        guard case .form(let request) = tap(.row(0), messages[2], with: writer, in: usage), case .paidAmount(_, _, let amount) = request.form else {
            Issue.record("Another amount opens the form")
            return
        }
        #expect(amount == 700)
        #expect(usage.payments.payment(id: netflix.id)?.paidAmounts == ["2026-11-05": 950])
    }
    
    @Test func aMarkOnADayThatIsNoLongerDueIsGone() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        var netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let card = ActionCard(action: .markPaid, rows: [WriteTarget(ref: .charge(payment: netflix.id, day: "2026-11-05"))])
        let message = try post(.action(card), in: usage)
        
        #expect(usage.run { writer.states(of: card) } == [.ready])
        
        netflix.firstBillDate = Fixture.day("2026-10-12")
        try usage.payments.save(netflix)
        
        #expect(usage.run { writer.states(of: card) } == [.gone])
        #expect(tap(.row(0), message, with: writer, in: usage) == .gone)
        #expect(usage.payments.payment(id: netflix.id)?.paidAmounts.isEmpty == true)
    }
    
    @Test func anAdjustmentStartsFromTheCurrentSumWithTheNamedAmount() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let id = UUID()
        let card = ActionCard(action: .adjustBalance, rows: [WriteTarget(ref: .balanceRecord(id), createID: id)], amount: 45_000, currencyCode: "USD")
        let message = try post(.action(card), in: usage)
        
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .balance(let draft, let marks) = request.form else {
            Issue.record("Adjust opens the correction")
            return
        }
        #expect(draft.id == id)
        #expect(draft.record == nil)
        #expect(!draft.isStart)
        #expect(draft.amount == 45_000)
        #expect(draft.currencyCode == "USD")
        #expect(marks.isEmpty)
        #expect(!usage.run { writer.formClosed(request, isSaved: false) })
        
        try usage.balance.save(BalanceRecord(id: id, amount: 45_000, currencyCode: "USD", now: Usage.now, calendar: Fixture.calendar))
        #expect(usage.run { writer.formClosed(request, isSaved: true) })
        #expect(tap(.row(0), message, with: writer, in: usage) == .already)
    }
    
    @Test func anAdjustmentSwitchesTheBalanceOnFirst() throws {
        let usage = try Usage()
        let id = UUID()
        let card = ActionCard(action: .adjustBalance, rows: [WriteTarget(ref: .balanceRecord(id), createID: id)], amount: 5_000)
        let message = try post(.action(card), in: usage)
        let refusing = makeWriter(usage) { _, _ in false }
        let writer = makeWriter(usage) { key, value in
            usage.balanceSettings.choose(value == "on")
            return key == .balance
        }
        usage.balanceSettings.choose(false)
        
        #expect(tap(.row(0), message, with: refusing, in: usage) == .failed)
        guard case .form(let request) = tap(.row(0), message, with: writer, in: usage), case .balance(let draft, _) = request.form else {
            Issue.record("Adjust opens the balance form")
            return
        }
        #expect(usage.balanceSettings.isOn)
        #expect(draft.id == id)
        #expect(draft.amount == 5_000)
        #expect(request.target == .balanceRecord(id))
        #expect(tap(.row(0), message, with: refusing, in: usage) != .failed)
    }
    
    @Test func aBulkPauseSkipsRowsAlreadyPausedOrGone() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        var spotify = try usage.payment("Spotify", 299, first: "2026-10-10", minutesAgo: 1)
        spotify.togglePause(today: Usage.now)
        try usage.payments.save(spotify)
        let hulu = try usage.payment("Hulu", 499, first: "2026-10-12", minutesAgo: 2)
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        let rows = [TargetRef.payment(netflix.id), .payment(spotify.id), .plan(salary.id), .payment(hulu.id)].map { WriteTarget(ref: $0) }
        let message = try post(.action(ActionCard(action: .pause, rows: rows, isBulk: true)), in: usage)
        let single = try post(.action(ActionCard(action: .pause, rows: rows)), in: usage)
        try usage.payments.delete(hulu)
        
        #expect(tap(.all, message, with: writer, in: usage) == .done)
        #expect(usage.payments.payment(id: netflix.id)?.isArchived == true)
        #expect(usage.payments.payment(id: spotify.id)?.isArchived == true)
        #expect(usage.plans.plan(id: salary.id)?.isArchived == true)
        
        guard case .action(let marked)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(marked.rows.map { $0.done } == [true, false, true, false])
        #expect(tap(.all, message, with: writer, in: usage) == .already)
        #expect(tap(.all, single, with: writer, in: usage) == .ignored)
    }
    
    @Test func earlyTapsLapsedPremiumAndGoneTargetsWriteNothing() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let message = try post(.action(ActionCard(action: .pause, rows: [WriteTarget(ref: .payment(netflix.id))])), in: usage)
        
        #expect(usage.run { writer.tap(.row(0), in: message, appearedAt: Usage.now.addingTimeInterval(-0.3), now: Usage.now) } == .ignored)
        
        usage.purchases.testTier = .free
        #expect(tap(.row(0), message, with: writer, in: usage) == .paywall)
        
        usage.purchases.testTier = .premium
        try usage.payments.delete(netflix)
        #expect(tap(.row(0), message, with: writer, in: usage) == .gone)
        #expect(usage.payments.payments.isEmpty)
    }
    
    // MARK: - Deletions
    
    @Test func aSingleDeleteUsesTheJournalsItemAndKeepsTheBalance() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let taxi = try usage.spend(500, on: "2026-11-14", note: "Такси")
        let message = try post(.deletion(DeletionCard(type: .spend, rows: [WriteTarget(ref: .spend(taxi.id))])), in: usage)
        let before = try await usage.balanceService.load(today: Usage.today).summary
        
        guard case .confirm(let pending) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("A delete asks first")
            return
        }
        #expect(pending.title == usage.run { CommonTitles().delete })
        #expect(pending.actionTitle == pending.title)
        #expect(pending.message == usage.run { SpendActions().deleteMessage(for: SpendItemFactory().item(for: taxi)) })
        #expect(await usage.run { await writer.confirm(pending) })
        #expect(usage.spends.spend(id: taxi.id) == nil)
        #expect(try await usage.balanceService.load(today: Usage.today).summary == before)
        #expect(before?.amount == 49_500)
        
        guard case .deletion(let marked)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays a deletion card")
            return
        }
        #expect(marked.rows.map { $0.done } == [true])
    }
    
    @Test func aLedgerEntryIsDeletedThroughItsJournalItem() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let flat = Asset(name: "Квартира", currencyCode: "RUB")
        try usage.assets.save(flat)
        let rent = Fixture.entry(.expense, 1_000, on: "2026-11-03", assetID: flat.id)
        try usage.entries.save(rent)
        let message = try post(.deletion(DeletionCard(type: .ledgerEntry, rows: [WriteTarget(ref: .ledgerEntry(rent.id))])), in: usage)
        
        guard case .confirm(let pending) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("A delete asks first")
            return
        }
        #expect(pending.message == usage.run { AssetEntryActions().deleteMessage(for: LedgerItemFactory().item(for: rent, asset: flat)) })
        #expect(await usage.run { await writer.confirm(pending) })
        #expect(usage.entries.entry(id: rent.id) == nil)
    }
    
    @Test func aBulkDeleteRunsOnceAndKeepsTheBalance() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let spends = try (0..<3).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)", note: "Кафе \($0)") }
        let gone = try usage.spend(400, on: "2026-11-15", note: "Кафе")
        let rows = (spends + [gone]).map { WriteTarget(ref: .spend($0.id)) }
        let message = try post(.deletion(DeletionCard(type: .spend, rows: rows, isBulk: true)), in: usage)
        let single = try post(.deletion(DeletionCard(type: .spend, rows: rows)), in: usage)
        #expect(usage.run { SpendActions().delete(SpendItemFactory().item(for: gone)) })
        let before = try await usage.balanceService.load(today: Usage.today).summary
        
        guard case .confirm(let pending) = tap(.all, message, with: writer, in: usage) else {
            Issue.record("A bulk delete asks first")
            return
        }
        #expect(pending.rows == [0, 1, 2])
        #expect(pending.title == L10n("\(3) Assistant.deleteExpenses.question"))
        #expect(pending.message == L10n("\(3) Assistant.deleteExpenses.message"))
        #expect(await usage.run { await writer.confirm(pending) })
        #expect(usage.spends.allSpends().isEmpty)
        #expect(try await usage.balanceService.load(today: Usage.today).summary == before)
        
        guard case .deletion(let marked)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays a deletion card")
            return
        }
        #expect(marked.rows.map { $0.done } == [true, true, true, false])
        #expect(tap(.all, single, with: writer, in: usage) == .ignored)
    }
    
    @Test func noBulkForOtherKindsOrOverTwenty() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let spends = (0...20).map { _ in WriteTarget(ref: .spend(UUID())) }
        let goals = [WriteTarget(ref: .goal(UUID())), WriteTarget(ref: .goal(UUID()))]
        let tooMany = try post(.deletion(DeletionCard(type: .spend, rows: spends, isBulk: true)), in: usage)
        let otherKind = try post(.deletion(DeletionCard(type: .goal, rows: goals, isBulk: true)), in: usage)
        let otherAction = try post(.action(ActionCard(action: .complete, rows: goals, isBulk: true)), in: usage)
        
        #expect(tap(.all, tooMany, with: writer, in: usage) == .ignored)
        #expect(tap(.all, otherKind, with: writer, in: usage) == .ignored)
        #expect(tap(.all, otherAction, with: writer, in: usage) == .ignored)
    }
    
    @Test func theBulkAlertNamesTheKindAndTheGoalParts() throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 100_000)
        try usage.goals.save(trip)
        let bonus = Fixture.record(.income, 10_000, on: "2026-11-20", note: "Премия")
        try usage.goalService.save(income: bonus, shares: [GoalShare(goalID: trip.id, amount: 2_000)])
        let gift = try usage.spend(5_000, on: "2026-11-21", kind: .income)
        let rent = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-01-01")
        let water = try usage.payment("Вода", 500, kind: .expense, first: "2026-01-02", minutesAgo: 1)
        let incomes = try post(.deletion(DeletionCard(type: .income, rows: [WriteTarget(ref: .income(bonus.id)), WriteTarget(ref: .income(gift.id))], isBulk: true)), in: usage)
        let bills = try post(.deletion(DeletionCard(type: .bill, rows: [WriteTarget(ref: .payment(rent.id)), WriteTarget(ref: .payment(water.id))], isBulk: true)), in: usage)
        
        guard case .confirm(let incomesAlert) = tap(.all, incomes, with: writer, in: usage), case .confirm(let billsAlert) = tap(.all, bills, with: writer, in: usage) else {
            Issue.record("Bulk deletes ask first")
            return
        }
        #expect(incomesAlert.title == L10n("\(2) Assistant.deleteIncomes.question"))
        #expect(incomesAlert.message == L10n("\(2) Assistant.deleteIncomes.goals"))
        #expect(billsAlert.title == L10n("\(2) Assistant.deleteBills.question"))
        #expect(billsAlert.message == L10n("\(2) Assistant.deleteBills.message"))
    }
    
    @Test func deletingACorrectionMovesTheSum() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        let correction = BalanceRecord(amount: 45_000, currencyCode: "RUB", now: Fixture.moment("2026-11-10", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        try usage.balance.save(correction)
        _ = try usage.spend(1_000, on: "2026-11-05")
        _ = try usage.spend(2_000, on: "2026-11-15")
        let message = try post(.deletion(DeletionCard(type: .balance, rows: [WriteTarget(ref: .balanceRecord(correction.id))])), in: usage)
        
        guard case .confirm(let pending) = tap(.row(0), message, with: writer, in: usage) else {
            Issue.record("A correction is deleted after the alert")
            return
        }
        #expect(pending.message == usage.run { BalanceActions().deleteMessage(for: correction) })
        #expect(try await usage.balanceService.load(today: Usage.today).summary?.amount == 43_000)
        #expect(await usage.run { await writer.confirm(pending) })
        #expect(try await usage.balanceService.load(today: Usage.today).summary?.amount == 47_000)
    }
    
    // MARK: - One change for several records
    
    @Test func everyTickIsKeptEvenWhenTheScreenIsBehind() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let spends = try (0..<3).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)", note: "Такси") }
        let card = try change(spends.map { .spend($0.id) }, to: "Поездки", in: usage)
        let message = try post(.action(card), in: usage)
        
        #expect([0, 2, 0].map { tap(.tick($0), message, with: writer, in: usage) } == [.updated, .updated, .updated])
        
        guard case .action(let stored)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(stored.excluded == [2])
        #expect(tap(.tick(3), message, with: writer, in: usage) == .ignored)
        #expect(tap(.row(0), message, with: writer, in: usage) == .ignored)
        #expect(usage.spends.allSpends().allSatisfy { $0.categoryID == nil })
    }
    
    @Test func onlyTickedRecordsChangeAndEachIsReadAgain() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let spends = try (0..<4).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0)", note: "Такси") }
        var card = try change(spends.map { .spend($0.id) }, to: "Поездки", in: usage)
        card.excluded = [1]
        let message = try post(.action(card), in: usage)
        let trips = card.proposal?.categoryID
        var edited = spends[0]
        edited.amount = 500
        edited.note = "В аэропорт"
        try usage.spends.save(edited)
        #expect(usage.run { SpendActions().delete(SpendItemFactory().item(for: spends[3])) })
        
        let pending = try pendingChange(tap(.all, message, with: writer, in: usage))
        
        #expect(pending.rows == [0, 2])
        #expect(!pending.needsNotifications)
        #expect(await usage.run { await writer.apply(pending) })
        
        edited.categoryID = trips
        #expect(usage.spends.spend(id: edited.id) == edited)
        #expect(usage.spends.spend(id: spends[1].id)?.categoryID == nil)
        #expect(usage.spends.spend(id: spends[2].id)?.categoryID == trips)
        #expect(usage.spends.spend(id: spends[3].id) == nil)
        
        guard case .action(let stored)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(stored.rows.map { $0.done } == [true, false, true, false])
        #expect(await !usage.run { await writer.apply(pending) })
        #expect(tap(.all, message, with: writer, in: usage) == .ignored)
        #expect(tap(.tick(1), message, with: writer, in: usage) == .updated)
        #expect(try pendingChange(tap(.all, message, with: writer, in: usage)).rows == [1])
    }
    
    @Test func aLongListIsSavedWholeAndTheBalanceStays() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let spends = (0..<201).map { Fixture.record(.spending, Decimal($0 + 1), on: "2026-11-\($0 % 18 + 10)", note: "Такси") }
        try await usage.spends.insert(spends) { _ in }
        let card = try change(spends.map { .spend($0.id) }, to: "Поездки", in: usage)
        var allowed = card
        allowed.rows.removeLast()
        let tooMany = try post(.action(card), in: usage)
        let message = try post(.action(allowed), in: usage)
        let before = try await usage.balanceService.load(today: Usage.today).summary
        
        #expect(tap(.all, tooMany, with: writer, in: usage) == .ignored)
        
        let pending = try pendingChange(tap(.all, message, with: writer, in: usage))
        
        #expect(pending.rows.count == 200)
        #expect(await usage.run { await writer.apply(pending) })
        #expect(usage.spends.allSpends().filter { $0.categoryID == card.proposal?.categoryID }.count == 200)
        #expect(try await usage.balanceService.load(today: Usage.today).summary == before)
        #expect(tap(.all, message, with: writer, in: usage) == .already)
        
        guard case .action(let stored)? = try await storedPayload(of: message, in: usage) else {
            Issue.record("The card stays an action card")
            return
        }
        #expect(stored.rows.allSatisfy { $0.done })
    }
    
    @Test func aReceivedPaydayStaysTiedToItsPlan() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        let receipt = try usage.receive(salary, planned: "2026-11-05")
        let category = try usage.categories.add(name: "Работа", kind: .income)
        let proposal = DraftPayload(id: UUID(), type: .income, categoryID: category)
        let message = try post(.action(ActionCard(action: .change, rows: [WriteTarget(ref: .income(receipt.id))], isBulk: true, proposal: proposal)), in: usage)
        
        let pending = try pendingChange(tap(.all, message, with: writer, in: usage))
        
        #expect(await usage.run { await writer.apply(pending) })
        
        let changed = try #require(usage.incomes.spend(id: receipt.id))
        #expect(changed.categoryID == category)
        #expect(changed.planID == salary.id)
        #expect(changed.planDay == receipt.planDay)
    }
    
    @Test func aReminderForSeveralPaymentsKeepsTheirMarks() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05", minutesAgo: 1)
        let spotify = try usage.payment("Spotify", 199, first: "2026-10-06")
        try usage.payments.setPaidAmount(950, on: Fixture.day("2026-11-05"), of: netflix.id)
        let proposal = DraftPayload(id: UUID(), type: .subscription, reminder: .oneDay)
        let rows = [netflix, spotify].map { WriteTarget(ref: .payment($0.id)) }
        let message = try post(.action(ActionCard(action: .change, rows: rows, isBulk: true, proposal: proposal)), in: usage)
        
        let pending = try pendingChange(tap(.all, message, with: writer, in: usage))
        
        #expect(pending.needsNotifications)
        #expect(await usage.run { await writer.apply(pending) })
        #expect(usage.payments.payments(ids: [netflix.id, spotify.id]).allSatisfy { $0.reminder == .oneDay })
        #expect(usage.payments.payment(id: netflix.id)?.paidAmounts == ["2026-11-05": 950])
        #expect(usage.payments.payment(id: netflix.id)?.amount == 799)
    }
    
    @Test func aCategoryDeletedMeanwhileClearsNothing() async throws {
        let usage = try Usage()
        let writer = makeWriter(usage)
        var ride = try usage.spend(100, on: "2026-11-10", note: "Такси")
        ride.categoryID = try usage.categories.add(name: "Разное", kind: .spending)
        try usage.spends.save(ride)
        let card = try change([.spend(ride.id)], to: "Поездки", in: usage)
        let message = try post(.action(card), in: usage)
        let trips = try #require(usage.categories.category(id: card.proposal?.categoryID))
        try await usage.categories.delete(trips)
        
        #expect(tap(.all, message, with: writer, in: usage) == .ignored)
        #expect(usage.spends.spend(id: ride.id)?.categoryID == ride.categoryID)
    }
    
    // MARK: - Helpers
    
    private func makeWriter(_ usage: Usage, settings: @escaping @MainActor (SettingKey, String) -> Bool = { _, _ in true }) -> CardWriter {
        usage.purchases.testTier = .premium
        return usage.run { CardWriter(applySetting: settings) }
    }
    
    private func post(_ payload: AssistantPayload, in usage: Usage) throws -> AssistantMessage {
        let chatID = UUID()
        try usage.chats.createChat(chatID, title: "Chat", now: Usage.now)
        return try usage.chats.append(payload, id: UUID(), to: chatID, now: Usage.now)
    }
    
    private func change(_ refs: [TargetRef], to category: String, in usage: Usage) throws -> ActionCard {
        let id = try usage.categories.add(name: category, kind: .spending)
        return ActionCard(action: .change, rows: refs.map { WriteTarget(ref: $0) }, isBulk: true, proposal: DraftPayload(id: UUID(), type: .spend, categoryID: id))
    }
    
    private func pendingChange(_ result: CardTapResult) throws -> PendingChange {
        let pending: PendingChange? = if case .change(let pending) = result { pending } else { nil }
        return try #require(pending)
    }
    
    private func copy(of message: AssistantMessage, with payload: AssistantPayload) -> AssistantMessage {
        var message = message
        message.payload = payload
        return message
    }
    
    private func tap(_ tap: CardTap, _ message: AssistantMessage, with writer: CardWriter, in usage: Usage) -> CardTapResult {
        usage.run { writer.tap(tap, in: message, appearedAt: armed, now: Usage.now) }
    }
    
    private func storedPayload(of message: AssistantMessage, in usage: Usage) async throws -> AssistantPayload? {
        try await usage.chats.loadMessages(of: message.chatID).first { $0.id == message.id }?.payload
    }
}
