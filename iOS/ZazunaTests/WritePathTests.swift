//
//  WritePathTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import SQLite3
import Testing

@MainActor
struct WritePathTests {
    private let today = Fixture.day("2026-11-20")
    
    @Test func receiveFollowsTheOutcomeAndReportsTheFormRoute() throws {
        let usage = try Usage()
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        let bonus = Fixture.plan("Премия", amount: nil, first: "2026-09-10", order: 1)
        try usage.plans.save(salary)
        try usage.plans.save(bonus)
        let actions = usage.run { IncomePlanActions() }
        let payday = ExpectedIncome(plan: salary, date: Fixture.day("2026-11-05"))
        let bonusDay = ExpectedIncome(plan: bonus, date: Fixture.day("2026-11-10"))
        
        guard case .ready(let receipt) = usage.run({ actions.outcome(for: payday) }) else {
            Issue.record("A plan with an amount is received in one tap")
            return
        }
        guard case .needsAmount(let draft) = usage.run({ actions.outcome(for: bonusDay) }) else {
            Issue.record("A plan without an amount asks for one")
            return
        }
        
        #expect(usage.run { actions.receive(payday) })
        #expect(usage.incomes.spend(id: receipt.id)?.amount == 90_000)
        #expect(!usage.run { actions.receive(bonusDay) })
        #expect(usage.router.spendForm?.id == draft.id)
        #expect(usage.incomes.spend(id: draft.id) == nil)
        #expect(!actions.changes.isShowingError)
    }
    
    @Test func restoringAGoalWithoutAFreeSlotReportsThePaywallRoute() throws {
        let usage = try Usage()
        let car = Goal(name: "Машина", currencyCode: "RUB", target: 1_000_000)
        var trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 100_000)
        trip.completedAt = Usage.now
        try usage.goals.save(car)
        try usage.goals.save(trip)
        let actions = usage.run { GoalActions() }
        
        #expect(!usage.run { actions.restore(trip) })
        #expect(usage.router.paywall == .goalLimit)
        #expect(usage.goals.goal(id: trip.id)?.isCompleted == true)
        #expect(usage.run { actions.complete(car) })
        #expect(usage.goals.goal(id: car.id)?.isCompleted == true)
    }
    
    @Test func actionsSharingOneRunnerRaiseOneErrorFlag() throws {
        let usage = try Usage()
        let runner = ChangeRunner()
        let spends = usage.run { SpendActions(changes: runner) }
        let payments = usage.run { PaymentActions(changes: runner) }
        try failWrites("BEFORE INSERT", on: "ZSPENDENTITY", in: usage)
        
        let isAdded = usage.run { spends.add([Fixture.record(.spending, 300, note: "Кафе")]) }
        
        #expect(!isAdded)
        #expect(runner.isShowingError)
        #expect(payments.changes.isShowingError)
        #expect(usage.spends.allSpends().isEmpty)
    }
    
    @Test func addingSpendsStoresTheirSnapshotsLikeRepeatToday() throws {
        let usage = try Usage()
        let actions = usage.run { SpendActions() }
        let coffee = Fixture.record(.spending, 5, on: "2026-11-27", code: "USD", note: "Coffee")
        let taxi = Fixture.record(.spending, 300, on: "2026-11-28", note: "Taxi")
        let expected = usage.run { MonthTotals().snapshot(of: coffee) }
        
        let isAdded = usage.run { actions.add([coffee, taxi]) }
        
        #expect(isAdded)
        #expect(usage.spends.allSpends().count == 2)
        #expect(usage.spends.spend(id: coffee.id)?.baseAmount == expected.baseAmount)
        #expect(usage.spends.spend(id: coffee.id)?.baseAmount == 450)
        #expect(usage.spends.spend(id: taxi.id)?.baseCode == Usage.baseCode)
        #expect(!actions.changes.isShowingError)
    }
    
    @Test func repeatingTwiceWithOneIDWritesOneRecord() throws {
        let usage = try Usage()
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let flat = Asset(name: "Квартира", currencyCode: "RUB")
        try usage.assets.save(flat)
        let rent = Fixture.entry(.expense, 1_000, on: "2026-11-03", assetID: flat.id)
        try usage.entries.save(rent)
        let spends = usage.run { SpendActions() }
        let entries = usage.run { AssetEntryActions() }
        let spendCopy = UUID()
        let entryCopy = UUID()
        
        let results = usage.run {
            [
                spends.repeatToday(lunch, id: spendCopy),
                spends.repeatToday(lunch, id: spendCopy),
                entries.repeatToday(rent, id: entryCopy),
                entries.repeatToday(rent, id: entryCopy)
            ]
        }
        
        #expect(results == [true, true, true, true])
        #expect(usage.spends.allSpends().count == 2)
        #expect(usage.spends.spend(id: spendCopy)?.day == Usage.today)
        #expect(usage.entries.entries(of: flat.id).count == 2)
        #expect(usage.entries.entry(id: entryCopy)?.day == Usage.today)
    }
    
    @Test func categoryNamesFollowOneRule() {
        let rule = CategoryNameRule()
        let cafe = PaymentCategory(customName: "Кафе", kind: .spending, sortOrder: 0)
        let rent = PaymentCategory(customName: "Аренда", kind: .expense, sortOrder: 0)
        let categories = [cafe, rent]
        
        #expect(!rule.isValid("   ", kind: .spending, among: categories, editing: nil))
        #expect(!rule.isValid(PaymentCategory.noCategoryTitle.uppercased(), kind: .spending, among: categories, editing: nil))
        #expect(!rule.isValid(" кафе ", kind: .spending, among: categories, editing: nil))
        #expect(rule.isValid("Кафе", kind: .income, among: categories, editing: nil))
        #expect(rule.isValid("кафе", kind: .spending, among: categories, editing: cafe.id))
        #expect(rule.isValid("Кофейни", kind: .spending, among: categories, editing: nil))
    }
    
    @Test func categoryActionsAddAndRenameThenRefreshTheJournals() throws {
        let usage = try Usage()
        let actions = usage.run { CategoryActions() }
        let spendRevision = usage.spends.revision
        let incomeRevision = usage.incomes.revision
        
        let id = try #require(usage.run { actions.add(name: " Кофейни ", kind: .spending) })
        
        #expect(usage.categories.category(id: id)?.title == "Кофейни")
        #expect(usage.spends.revision > spendRevision)
        #expect(usage.incomes.revision > incomeRevision)
        #expect(usage.run { actions.add(name: "кофейни", kind: .spending) } == nil)
        
        let category = try #require(usage.categories.category(id: id))
        let renameRevision = usage.spends.revision
        
        #expect(usage.run { actions.rename(category, to: "Кофе") })
        #expect(usage.categories.category(id: id)?.title == "Кофе")
        #expect(usage.spends.revision > renameRevision)
        #expect(!usage.run { actions.rename(category, to: PaymentCategory.noCategoryTitle) })
        #expect(!actions.changes.isShowingError)
    }
    
    @Test func deletingTwentyRecordsAtOnceKeepsTheBalanceInOneChunk() async throws {
        let usage = try Usage()
        let service = usage.balanceService
        let keeper = usage.balanceKeeper(service: service)
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar))
        let spends = try (0..<15).map { try usage.spend(Decimal(100 + $0), on: "2026-11-1\($0 % 10)", note: "Кафе \($0)") }
        let incomes = try (0..<5).map { try usage.spend(Decimal(1_000 + $0), on: "2026-11-05", kind: .income) }
        let before = try await service.load(today: today).summary
        var chunks: [[UUID]] = []
        
        try await keeper.delete(spendIDs: spends.map(\.id), incomeIDs: incomes.map(\.id), paymentIDs: [], now: Fixture.moment("2026-11-20", 12)) { chunks.append($0) }
        
        let after = try await service.load(today: today).summary
        
        #expect(chunks.map(\.count) == [20])
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(before?.amount == Decimal(50_000 - 1_605 + 5_010))
        #expect(after == before)
    }
    
    @Test func excludingARecordGivesTheBalanceWithoutIt() async throws {
        let usage = try Usage()
        let service = usage.balanceService
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        let correction = BalanceRecord(amount: 45_000, currencyCode: "RUB", now: Fixture.moment("2026-11-10", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        try usage.balance.save(correction)
        _ = try usage.spend(1_000, on: "2026-11-05")
        _ = try usage.spend(2_000, on: "2026-11-15")
        
        let withoutCorrection = try await service.load(today: today, excluding: correction.id).summary
        let withoutStart = try await service.load(today: today, excluding: start.id).summary
        try usage.balance.delete(correction)
        let afterDeleting = try await service.load(today: today).summary
        
        #expect(withoutCorrection?.amount == 47_000)
        #expect(withoutCorrection == afterDeleting)
        #expect(withoutStart?.amount == 43_000)
    }
    
    @Test func excludingTheOnlyRecordLeavesNoBalance() async throws {
        let usage = try Usage()
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        
        #expect(try await usage.balanceService.load(today: today, excluding: start.id).summary == nil)
        #expect(try await usage.balanceService.load(today: today).summary?.amount == 50_000)
    }
    
    @Test func everyDeletionReportsItsRun() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-05")
        let lunch = try usage.spend(250, on: "2026-11-02", note: "Обед")
        let salary = Fixture.plan()
        try usage.plans.save(salary)
        let car = Goal(name: "Машина", currencyCode: "RUB", target: 1_000_000)
        let deposit = GoalMove(goalID: car.id, amount: 10_000, currencyCode: "RUB")
        try usage.goals.save(car, initial: deposit)
        let loan = Debt(name: "Кредит", amount: 100_000, currencyCode: "RUB")
        let repayment = DebtPayment(debtID: loan.id, amount: 5_000, currencyCode: "RUB")
        try usage.debts.save(loan, initial: repayment)
        let flat = Asset(name: "Квартира", currencyCode: "RUB")
        try usage.assets.save(flat)
        let rent = Fixture.entry(.expense, 1_000, on: "2026-11-03", assetID: flat.id)
        try usage.entries.save(rent)
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-11-01", 9), calendar: Fixture.calendar)
        try usage.balance.save(start)
        
        let results = usage.run {
            [
                SpendActions().delete(SpendItemFactory().item(for: lunch)),
                PaymentActions().delete(netflix),
                IncomePlanActions().delete(salary),
                GoalMoveActions().delete(deposit),
                GoalActions().delete(car),
                DebtPaymentActions().delete(repayment),
                DebtActions().delete(loan),
                AssetEntryActions().delete(LedgerItemFactory().item(for: rent, asset: flat)),
                AssetActions().delete(flat),
                BalanceActions().delete(start)
            ]
        }
        
        #expect(results == Array(repeating: true, count: 10))
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.payments.payments.isEmpty)
        #expect(usage.plans.plans.isEmpty)
        #expect(usage.goals.goals.isEmpty)
        #expect(usage.debts.debt(id: loan.id) == nil)
        #expect(usage.assets.assets.isEmpty)
        #expect(!usage.balance.hasRecords)
    }
    
    @Test func aFailedDeletionReportsFalse() throws {
        let usage = try Usage()
        let loan = Debt(name: "Кредит", amount: 100_000, currencyCode: "RUB")
        try usage.debts.save(loan)
        let actions = usage.run { DebtActions() }
        try failWrites("BEFORE DELETE", on: "ZDEBTENTITY", in: usage)
        
        #expect(!usage.run { actions.delete(loan) })
        #expect(actions.changes.isShowingError)
        #expect(usage.debts.debt(id: loan.id) != nil)
    }
    
    private func failWrites(_ timing: String, on table: String, in usage: Usage) throws {
        let trigger = "CREATE TRIGGER failWrites \(timing) ON \(table) BEGIN SELECT json('write failed'); END"
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        
        let opened = sqlite3_open(usage.url.path(percentEncoded: false), &database)
        try #require(opened == SQLITE_OK)
        
        let created = sqlite3_exec(database, trigger, nil, nil, nil)
        try #require(created == SQLITE_OK)
    }
}
