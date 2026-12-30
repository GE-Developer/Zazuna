//
//  UserBalanceTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Observation
import Testing

@MainActor
struct UserBalanceTests {
    private let today = Fixture.day("2026-11-20")
    
    private func balance(_ amount: Decimal?, excluded: Int = 0) -> BalanceSummary {
        BalanceSummary(amount: amount, excludedCount: excluded)
    }
    
    @discardableResult
    private func save(_ amount: Decimal, at moment: Date, code: String = "RUB", in usage: Usage) throws -> BalanceRecord {
        let record = BalanceRecord(amount: amount, currencyCode: code, now: moment, calendar: Fixture.calendar)
        try usage.balance.save(record)
        return record
    }
    
    private func receive(_ plan: IncomePlan, planned day: String, on markDay: String, at hour: Double, in usage: Usage) throws {
        let expectation = ExpectedIncome(plan: plan, date: Fixture.day(day))
        
        guard case .ready(var receipt) = usage.planService.outcome(for: expectation, today: Fixture.day(markDay)) else {
            Issue.record("A plan with an amount is received in one tap")
            return
        }
        
        receipt.createdAt = Fixture.moment(markDay, hour)
        try usage.planService.record(receipt)
    }
    
    private func imported(_ kind: JournalKind, _ amount: Decimal, on day: String, at moment: Date, code: String = "RUB") -> Spend {
        var spend = Fixture.record(kind, amount, on: day, code: code)
        spend.createdAt = moment
        spend.importDay = Fixture.calendar.dayString(from: moment)
        return SpendCalculator().snapshot(of: spend, baseCode: Usage.baseCode) { Usage.toBase($0, $1) }
    }
    
    @discardableResult
    private func importedPayment(_ name: String, _ amount: Decimal?, first: String, on day: String, id: UUID = UUID(), in payments: PaymentStore) throws -> Payment {
        var payment = Fixture.payment(name: name, amount: amount, first: first)
        payment.id = id
        payment.importDay = day
        payment.createdAt = Fixture.moment(day, 12)
        try payments.save(payment)
        return payment
    }
    
    private func freeAccount(isResolved: Bool, in usage: Usage) throws -> (payments: PaymentStore, service: BalanceService, keeper: BalanceKeeper) {
        let purchases = PurchaseManager(defaults: TestPlace.defaults())
        
        if isResolved {
            purchases.applyStore(.free)
            purchases.applyGift(false, isResolved: true)
        }
        
        let payments = PaymentStore(stack: usage.stack, purchases: purchases)
        let service = BalanceService(store: usage.balance, payments: payments, spends: usage.spends, incomes: usage.incomes, currency: try Usage.currency())
        return (payments, service, BalanceKeeper(store: usage.balance, service: service, payments: payments, spends: usage.spends, incomes: usage.incomes))
    }
    
    private func threeSubscriptions(in payments: PaymentStore) throws -> [Payment] {
        let rows: [(String, Decimal, String, Double)] = [("Netflix", 1_000, "2026-01-05", 3), ("Spotify", 2_000, "2026-01-10", 2), ("iCloud", 4_000, "2026-01-15", 1)]
        
        return try rows.map { name, amount, first, minutes in
            var payment = Fixture.payment(name: name, amount: amount, first: first)
            payment.createdAt = Fixture.moment("2026-01-01", 12 - minutes / 60)
            try payments.save(payment)
            return payment
        }
    }
    
    @Test func monthWithSalaryRentCoffeeAndACorrection() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let salary = Fixture.plan("Зарплата", amount: 150_000, first: "2026-09-05")
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-03", minutesAgo: 2)
        _ = try usage.payment("Netflix", 799, first: "2026-01-15", minutesAgo: 1)
        try usage.planService.save(salary)
        try save(120_000, at: Fixture.moment("2026-11-01", 10), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-05", at: 12, in: usage)
        
        for day in ["2026-11-02", "2026-11-04", "2026-11-06"] {
            _ = try usage.spend(350, on: day, note: "Кофе", createdAt: Fixture.moment(day, 9))
        }
        
        #expect(try await service.load(today: Fixture.day("2026-11-10")).summary == balance(Decimal(223_950)))
        
        try save(225_000, at: Fixture.moment("2026-11-10", 20), in: usage)
        _ = try usage.spend(400, on: "2026-11-12", note: "Кофе", createdAt: Fixture.moment("2026-11-12", 9))
        
        #expect(try await service.load(today: Fixture.day("2026-11-10")).summary == balance(Decimal(225_000)))
        #expect(try await service.load(today: today).summary == balance(Decimal(223_801)))
        #expect(try await service.steps().map(\.difference) == [nil, Decimal(1_050)])
        #expect(try await service.steps().map(\.isStart) == [true, false])
    }
    
    @Test func rightAfterSavingTheBalanceEqualsTheTypedSum() async throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let service = usage.balanceService(currency: try Usage.currency())
        let morning = Fixture.moment("2026-11-28", 10)
        var power = Fixture.payment(name: "Свет", kind: .expense, amount: nil, first: "2026-11-28")
        power.createdAt = Fixture.day("2026-01-01")
        try save(80_000, at: Fixture.moment("2026-11-18", 9), in: usage)
        _ = try usage.spend(1_500, on: "2026-11-23", createdAt: morning)
        _ = try usage.spend(700, on: "2026-11-28", createdAt: morning)
        _ = try usage.spend(20, on: "2026-11-26", code: "USD", createdAt: morning)
        _ = try usage.spend(5, on: "2026-11-27", code: "ZZZ", createdAt: morning)
        _ = try usage.spend(3_000, on: "2026-12-01", createdAt: morning)
        _ = try usage.spend(12_000, on: "2026-11-25", kind: .income, createdAt: morning)
        let rent = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-11-28", minutesAgo: 3)
        _ = try usage.payment("Связь", 600, first: "2026-11-24", minutesAgo: 2)
        try usage.payments.save(power)
        try usage.run(at: morning) {
            try usage.payments.setPaidAmount(31_000, on: Usage.today, of: rent.id)
            try usage.payments.setPaidAmount(2_400, on: Usage.today, of: power.id)
        }
        
        let computed = try #require(try await service.load(today: Usage.now).summary?.amount)
        let negative = try #require(Decimal(string: "-3250.75"))
        
        #expect(computed == Decimal(54_000))
        #expect(try await service.load(today: Usage.now).summary?.excludedCount == 1)
        
        for (minute, typed) in [computed, Decimal(0), negative, Decimal(1_000_000)].enumerated() {
            let now = Usage.now.addingTimeInterval(Double(minute) * 60)
            try save(typed, at: now, in: usage)
            
            #expect(try await service.load(today: now).summary == balance(typed))
        }
        
        let now = Usage.now.addingTimeInterval(3_600)
        try save(100, at: now, code: "USD", in: usage)
        
        #expect(try await service.load(today: now).summary == balance(Decimal(9_000)))
        #expect(try await service.steps().map(\.difference)[1] == Decimal(0))
    }
    
    @Test func goalsDebtsAndLedgerNeverMoveTheBalance() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let trip = Goal(name: "Отпуск", currencyCode: "RUB", target: 100_000)
        let loan = Debt(name: "Кредит", amount: 100_000, currencyCode: "RUB")
        let cash = Asset(name: "Наличные", amount: 30_000, currencyCode: "RUB", category: .cash)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try usage.goals.save(trip, initial: GoalMove(goalID: trip.id, amount: 20_000, currencyCode: "RUB", day: Fixture.day("2026-11-03")))
        try usage.moves.save(GoalMove(goalID: trip.id, kind: .withdrawal, amount: 5_000, currencyCode: "RUB", day: Fixture.day("2026-11-04")))
        try usage.debts.save(loan, initial: DebtPayment(debtID: loan.id, amount: 5_000, currencyCode: "RUB", day: Fixture.day("2026-11-05")))
        try usage.debts.save(DebtPayment(debtID: loan.id, amount: 2_000, currencyCode: "RUB", day: Fixture.day("2026-11-06")))
        try usage.assets.save(cash)
        try usage.entries.save(Fixture.entry(.income, 1_000, on: "2026-11-07", assetID: cash.id))
        try usage.entries.save(Fixture.entry(.expense, 500, on: "2026-11-08", assetID: cash.id))
        
        #expect(usage.debts.payments(of: loan.id).count == 2)
        #expect(usage.entries.entries(of: cash.id).count == 2)
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        
        let income = SpendCalculator().snapshot(of: Fixture.record(.income, 10_000, on: "2026-11-09"), baseCode: Usage.baseCode) { Usage.toBase($0, $1) }
        try usage.goalService.save(income: income, shares: [GoalShare(goalID: trip.id, amount: 3_000)])
        
        #expect(usage.moves.parts(ofIncome: income.id).map(\.amount) == [Decimal(3_000)])
        #expect(try await service.load(today: today).summary == balance(Decimal(60_000)))
    }
    
    @Test func moneyLentNeverMovesTheBalanceTrendsOrIncome() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        _ = try usage.spend(300, on: "2026-11-05", createdAt: Fixture.moment("2026-11-05", 10))
        _ = try usage.spend(1_000, on: "2026-11-06", kind: .income, createdAt: Fixture.moment("2026-11-06", 10))
        let months = usage.history()
        let sasha = try usage.debt("Саша", 5_000, kind: .lent, repaid: 1_000)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_700)))
        #expect(usage.history() == months)
        
        try usage.debts.save(DebtPayment(debtID: sasha.id, amount: 4_000, currencyCode: "RUB", day: Fixture.day("2026-11-12")))
        
        #expect(usage.debts.isRepaid(sasha.id))
        #expect(try await service.load(today: today).summary == balance(Decimal(50_700)))
        #expect(usage.history() == months)
        #expect(usage.incomes.allSpends().map(\.amount) == [Decimal(1_000)])
        
        try usage.debts.delete(sasha)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_700)))
        #expect(usage.history() == months)
    }
    
    @Test func lockedPaymentsAreLeftOutAndReturnWithPremium() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        _ = try usage.payment("Netflix", 1_000, first: "2026-01-05", minutesAgo: 3)
        _ = try usage.payment("Spotify", 2_000, first: "2026-01-10", minutesAgo: 2)
        let locked = try usage.payment("iCloud", 4_000, first: "2026-01-15", minutesAgo: 1)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(usage.payments.lockedPayments.map(\.id) == [locked.id])
        #expect(try await service.load(today: today).summary == balance(Decimal(47_000)))
        
        usage.purchases.testTier = .premium
        #expect(usage.payments.lockedPayments.isEmpty)
        #expect(try await service.load(today: today).summary == balance(Decimal(43_000)))
        usage.purchases.testTier = nil
        
        #expect(try await service.load(today: today).summary == balance(Decimal(47_000)))
    }
    
    @Test func importAndItsDeletionLeaveTheSumAndTheHistoryAlone() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let moment = Fixture.moment("2026-11-16", 10)
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        _ = try usage.spend(1_000, on: "2026-11-12", createdAt: Fixture.moment("2026-11-12", 10))
        try save(48_500, at: Fixture.moment("2026-11-13", 9), in: usage)
        let differences: [Decimal?] = [nil, -500]
        
        #expect(try await service.load(today: today).summary == balance(Decimal(48_500)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        var spendIDs: [UUID] = []
        var incomeIDs: [UUID] = []
        try await usage.spends.insert([
            imported(.spending, 300, on: "2026-11-05", at: moment),
            imported(.spending, 400, on: "2026-11-12", at: moment),
            imported(.spending, 500, on: "2026-11-16", at: moment),
            imported(.spending, 600, on: "2026-11-18", at: moment)
        ]) { spendIDs += $0 }
        try await usage.incomes.insert([
            imported(.income, 2_000, on: "2026-11-08", at: moment),
            imported(.income, 700, on: "2026-11-15", at: moment)
        ]) { incomeIDs += $0 }
        
        #expect(spendIDs.count == 4)
        #expect(incomeIDs.count == 2)
        #expect(try await service.load(today: today).summary == balance(Decimal(48_500)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        try await keeper.delete(spendIDs: spendIDs, incomeIDs: incomeIDs, paymentIDs: [], now: Fixture.moment("2026-11-20", 12)) { _ in }
        
        #expect(usage.spends.allSpends().count == 1)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(try await service.load(today: today).summary == balance(Decimal(48_500)))
        #expect(try await service.steps().map { $0.difference } == differences)
        #expect(usage.balance.shifts.isEmpty)
    }
    
    @Test func switchingTheMainCurrencyRevaluesAtOnce() async throws {
        let usage = try Usage()
        let currency = try Usage.currency()
        let service = usage.balanceService(currency: currency)
        try save(9_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        _ = try usage.spend(10, on: "2026-11-03", code: "USD", createdAt: Fixture.moment("2026-11-03", 10))
        _ = try usage.spend(1_800, on: "2026-11-04", createdAt: Fixture.moment("2026-11-04", 10))
        _ = try usage.spend(4_500, on: "2026-11-06", kind: .income, createdAt: Fixture.moment("2026-11-06", 10))
        _ = try usage.payment("iCloud", 10, code: "USD", first: "2026-01-10")
        
        #expect(try await service.load(today: today).summary == balance(Decimal(9_900)))
        
        currency.baseCode = "USD"
        
        #expect(try await service.load(today: today).summary == balance(Decimal(110)))
        
        currency.baseCode = "RUB"
        
        #expect(try await service.load(today: today).summary == balance(Decimal(9_900)))
    }
    
    @Test func plainStoreDeletionGivesBackTheChargesSinceTheBase() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let gym = try usage.payment("Фитнес", 1_000, first: "2026-01-05")
        let december = Fixture.day("2026-12-10")
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(48_000)))
        
        try usage.payments.delete(gym)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(50_000)))
    }
    
    @Test func newDraftIsAStartWithoutRecordsAndARoundedAdjustmentWithThem() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        await service.refresh(today: today)
        let empty = service.newDraft()
        
        #expect(empty == BalanceDraft(id: empty.id, record: nil, isStart: true, amount: nil, currencyCode: "RUB", computed: nil, isApproximate: false))
        #expect(service.newDraft().id != empty.id)
        
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        let small = try #require(Decimal(string: "1.1111"))
        _ = try usage.spend(small, on: "2026-11-12", code: "USD", createdAt: Fixture.moment("2026-11-12", 10))
        
        let exact = try #require(Decimal(string: "49900.001"))
        let rounded = Decimal(49_900)
        await service.refresh(today: today)
        let adjustment = service.newDraft()
        
        #expect(try await service.load(today: today).summary == balance(exact))
        #expect(adjustment == BalanceDraft(id: adjustment.id, record: nil, isStart: false, amount: rounded, currencyCode: "RUB", computed: rounded, isApproximate: false))
        
        _ = try usage.spend(5, on: "2026-11-13", code: "ZZZ", createdAt: Fixture.moment("2026-11-13", 10))
        await service.refresh(today: today)
        
        #expect(service.newDraft().isApproximate)
        #expect(service.newDraft().amount == rounded)
    }
    
    @Test func editDraftKeepsTheRecordAndItsKind() throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let amount = try #require(Decimal(string: "-1250.5"))
        let start = try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let adjustment = try save(amount, at: Fixture.moment("2026-11-10", 9), code: "GEL", in: usage)
        
        #expect(service.editDraft(for: start) == BalanceDraft(id: start.id, record: start, isStart: true, amount: Decimal(50_000), currencyCode: "RUB", computed: nil, isApproximate: false))
        #expect(service.editDraft(for: adjustment) == BalanceDraft(id: adjustment.id, record: adjustment, isStart: false, amount: amount, currencyCode: "GEL", computed: nil, isApproximate: false))
        
        try usage.balance.delete(start)
        
        #expect(service.editDraft(for: adjustment).isStart)
    }
    
    @Test func confirmingTheComputedSumPinsIt() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let now = Fixture.moment("2026-11-06", 15)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        _ = try usage.spend(1_000, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        
        await service.refresh(today: now)
        let draft = service.newDraft()
        let amount = try #require(draft.amount)
        try usage.balance.save(BalanceRecord(id: draft.id, amount: amount, currencyCode: draft.currencyCode, now: now, calendar: Fixture.calendar))
        
        #expect(amount == Decimal(49_000))
        #expect(try await service.load(today: today).summary == balance(Decimal(49_000)))
        #expect(try await service.steps().last?.difference == Decimal(0))
        
        _ = try usage.spend(300, on: "2026-11-04", createdAt: Fixture.moment("2026-11-08", 10))
        
        #expect(try await service.load(today: today).summary == balance(Decimal(49_000)))
        #expect(try await service.steps().last?.difference == Decimal(300))
    }
    
    @Test func untouchedAdjustmentLeftOpenPastMidnightRefreshesInsteadOfPinningTheOldSum() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let editor = BalanceEditor(calendar: Fixture.calendar)
        let morning = Fixture.moment("2026-11-15", 8)
        _ = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-01-15")
        try save(50_000, at: Fixture.moment("2026-11-14", 9), in: usage)
        
        await service.refresh(today: Fixture.moment("2026-11-14", 23.5))
        let opened = service.newDraft()
        await service.refresh(today: morning)
        let fresh = try #require(editor.refreshed(opened, with: service.newDraft(), isUntouched: true))
        let amount = try #require(fresh.amount)
        
        #expect(opened.amount == Decimal(50_000))
        #expect(editor.refreshed(opened, with: service.newDraft(), isUntouched: false) == nil)
        #expect(fresh == BalanceDraft(id: opened.id, record: nil, isStart: false, amount: 20_000, currencyCode: "RUB", computed: 20_000, isApproximate: false))
        
        try usage.balance.save(editor.record(from: fresh, amount: amount.magnitude, isNegative: amount < 0, currencyCode: fresh.currencyCode, now: morning))
        await service.refresh(today: morning)
        
        #expect(try await service.load(today: morning).summary == balance(Decimal(20_000)))
        #expect(try await service.steps().map(\.difference) == [nil, Decimal(0)])
        #expect(editor.refreshed(fresh, with: service.newDraft(), isUntouched: true) == nil)
    }
    
    @Test func markAfterTheCorrectionOnTheBillDayIsSubtracted() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let rent = try usage.payment("Аренда", 1_000, kind: .expense, first: "2026-01-10", minutesAgo: 2)
        let power = try usage.payment("Свет", 2_000, kind: .expense, first: "2026-01-10", minutesAgo: 1)
        let billDay = Fixture.day("2026-11-10")
        try usage.run(at: Fixture.moment("2026-11-10", 18)) { try usage.payments.setPaidAmount(1_100, on: billDay, of: rent.id) }
        try usage.run(at: Fixture.moment("2026-11-10", 8)) { try usage.payments.setPaidAmount(2_300, on: billDay, of: power.id) }
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        
        #expect(try usage.reopened().payments.payment(id: rent.id)?.markedAt == ["2026-11-10": Fixture.moment("2026-11-10", 18)])
        #expect(try await service.load(today: today).summary == balance(Decimal(49_900)))
    }
    
    @Test func refreshFollowsEveryStore() async throws {
        let usage = try Usage()
        let currency = try Usage.currency()
        let service = usage.balanceService(currency: currency)
        await service.refresh(today: today)
        
        #expect(service.current == BalanceState(baseCode: "RUB", summary: nil, widget: nil, movement: nil))
        #expect(try await service.steps().isEmpty)
        
        try save(9_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(9_000)))
        
        _ = try usage.spend(900, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(8_100)))
        
        _ = try usage.spend(1_800, on: "2026-11-04", kind: .income, createdAt: Fixture.moment("2026-11-04", 10))
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(9_900)))
        
        let phone = try usage.payment("Связь", 450, first: "2026-01-05")
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(9_450)))
        
        try usage.payments.setPaidAmount(540, on: Fixture.day("2026-11-05"), of: phone.id)
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(9_360)))
        
        currency.baseCode = "USD"
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(104)))
        
        await service.refresh(today: Fixture.day("2026-12-05"))
        
        #expect(service.current?.summary == balance(Decimal(99)))
        
        try save(200, at: Fixture.moment("2026-11-20", 9), code: "USD", in: usage)
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(200)))
        #expect(try await service.steps().map(\.difference) == [nil, Decimal(96)])
    }
    
    @Test func currentFollowsRefreshAndNotifiesObservers() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let changes = Recorder<Bool>()
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        await service.refresh(today: today)
        
        withObservationTracking {
            _ = service.current
        } onChange: {
            changes.append(true)
        }
        
        _ = try usage.spend(500, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        
        #expect(changes.values.isEmpty)
        #expect(service.current?.summary == balance(Decimal(50_000)))
        
        await service.refresh(today: today)
        
        #expect(changes.values == [true])
        #expect(service.current?.summary == balance(Decimal(49_500)))
    }
    
    @Test func resetClearsTheStateAndTheNextRefreshLoadsAgain() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        await service.refresh(today: today)
        let key = service.key
        
        service.reset()
        
        #expect(service.current == nil)
        
        await service.refresh(today: today)
        
        #expect(service.key == key)
        #expect(service.current?.summary == balance(Decimal(50_000)))
    }
    
    @Test func keyFollowsPremium() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        _ = try usage.payment("Netflix", 1_000, first: "2026-01-05", minutesAgo: 3)
        _ = try usage.payment("Spotify", 2_000, first: "2026-01-10", minutesAgo: 2)
        _ = try usage.payment("iCloud", 4_000, first: "2026-01-15", minutesAgo: 1)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        await service.refresh(today: today)
        let free = service.key
        
        #expect(service.current?.summary == balance(Decimal(47_000)))
        
        usage.purchases.testTier = .premium
        await service.refresh(today: today)
        
        #expect(service.key != free)
        #expect(service.current?.summary == balance(Decimal(43_000)))
        
        usage.purchases.testTier = nil
        await service.refresh(today: today)
        
        #expect(service.current?.summary == balance(Decimal(47_000)))
    }
    
    @Test func stateCarriesItsBaseCode() async throws {
        let usage = try Usage()
        let currency = try Usage.currency()
        let service = usage.balanceService(currency: currency)
        
        #expect(try await service.load(today: today) == BalanceState(baseCode: "RUB", summary: nil, widget: nil, movement: nil))
        
        try save(9_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        currency.baseCode = "USD"
        await service.refresh(today: today)
        currency.baseCode = "RUB"
        let dollars = WidgetBalance(day: "2026-11-20", amount: 100, excludedCount: 0, changes: [])
        
        #expect(service.current == BalanceState(baseCode: "USD", summary: balance(Decimal(100)), widget: dollars, movement: BalanceMovement(spent: 0, received: 0)))
        #expect(service.newDraft().currencyCode == "USD")
        #expect(service.newDraft().amount == Decimal(100))
        
        await service.refresh(today: today)
        
        #expect(service.current?.baseCode == "RUB")
        #expect(service.newDraft().amount == Decimal(9_000))
    }
    
    @Test func widgetBalanceCarriesTodayAndTheFutureChanges() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        
        #expect(try await service.load(today: today).widget == nil)
        
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        _ = try usage.spend(1_000, on: "2026-11-12", createdAt: Fixture.moment("2026-11-12", 10))
        _ = try usage.spend(5, on: "2026-11-13", code: "ZZZ", createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.spend(300, on: "2026-11-24", createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.spend(2_000, on: "2026-11-24", kind: .income, createdAt: Fixture.moment("2026-11-13", 10))
        _ = try usage.payment("Netflix", 799, first: "2026-01-21")
        
        let expected = WidgetBalance(
            day: "2026-11-20",
            amount: 49_000,
            excludedCount: 1,
            changes: [WidgetBalance.Change(day: "2026-11-24", amount: 1_700, excludedCount: 0)]
        )
        
        #expect(try await service.load(today: today).widget == expected)
        
        try save(100, at: Fixture.moment("2026-11-20", 10), code: "ZZZ", in: usage)
        
        #expect(try await service.load(today: today).summary == balance(nil, excluded: 1))
        #expect(try await service.load(today: today).widget == nil)
    }
    
    // MARK: - Deleting regular items
    
    @Test func deletingASubscriptionKeepsWhatItAlreadyCharged() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-10")
        let start = try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-01-05")
        let kept = BalanceShift(
            item: netflix.id,
            record: BalanceRecord(id: .shift(of: netflix.id, after: start.id), amount: -799, currencyCode: "RUB", day: Fixture.day("2026-12-01"), createdAt: Fixture.moment("2026-12-01", 9).addingTimeInterval(1))
        )
        
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        
        #expect(usage.payments.payments.isEmpty)
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        #expect(try await service.load(today: Fixture.day("2027-01-10")).summary == balance(Decimal(49_201)))
        #expect(usage.balance.records == [start])
        #expect(try await service.steps().count == 1)
        #expect(usage.balance.shifts == [kept])
        #expect(try usage.reopened().balance.shifts == usage.balance.shifts)
    }
    
    @Test func deletingARegularExpenseKeepsEveryDifferenceInTheHistory() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-10")
        let rent = try usage.payment("Аренда", 30_000, kind: .expense, first: "2026-01-03")
        let start = try save(100_000, at: Fixture.moment("2026-10-01", 9), in: usage)
        _ = try usage.spend(500, on: "2026-10-10", createdAt: Fixture.moment("2026-10-10", 12))
        try save(69_000, at: Fixture.moment("2026-10-20", 9), in: usage)
        let latest = try save(39_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(9_000)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(-500), Decimal(0)])
        
        try keeper.delete(rent, now: Fixture.moment("2026-12-10", 12))
        
        #expect(try await service.load(today: december).summary == balance(Decimal(9_000)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(-500), Decimal(0)])
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-30_000), Decimal(-30_000), Decimal(-30_000)])
        
        try usage.balance.delete(latest)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(9_000)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(-500)])
        
        try usage.balance.delete(start)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(9_000)))
        #expect(try await service.steps().map { $0.difference } == [nil])
    }
    
    @Test func deletingARegularIncomeKeepsTheReceivedSalary() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.planService.save(salary)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-05", at: 12, in: usage)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(140_000)))
        
        try usage.planService.delete(salary)
        let incomes = usage.incomes.allSpends()
        
        #expect(usage.plans.plans.isEmpty)
        #expect(incomes.count == 1)
        #expect(incomes.first?.planID == nil)
        #expect(incomes.first?.amount == Decimal(90_000))
        #expect(incomes.first?.keptPlanDay == "2026-11-05")
        #expect(try await service.load(today: today).summary == balance(Decimal(140_000)))
        #expect(usage.balance.shifts.isEmpty)
        #expect(try usage.stack.count(of: BalanceEntity.self) == 1)
    }
    
    @Test func deletedPlanReceiptKeepsCountingFromItsPlanDay() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.planService.save(salary)
        try save(50_000, at: Fixture.moment("2026-11-07", 9), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-08", at: 10, in: usage)
        
        #expect(usage.incomes.allSpends().map { $0.planDay } == ["2026-11-05"])
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        
        try usage.planService.delete(salary)
        
        #expect(usage.incomes.allSpends().map { $0.planDay } == [nil])
        #expect(usage.incomes.allSpends().map { $0.keptPlanDay } == ["2026-11-05"])
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(usage.balance.shifts.isEmpty)
        
        let reopened = try usage.reopened()
        
        #expect(reopened.incomes.allSpends().map { $0.keptPlanDay } == ["2026-11-05"])
        #expect(try await reopened.balanceService(currency: try Usage.currency()).load(today: today).summary == balance(Decimal(50_000)))
    }
    
    @Test func lateSalaryOfADeletedPlanKeepsBothDifferences() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        let differences: [Decimal?] = [nil, -88_000, 90_000]
        try usage.planService.save(salary)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try save(52_000, at: Fixture.moment("2026-11-06", 9), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-08", at: 10, in: usage)
        try save(142_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(142_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        try usage.planService.delete(salary)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(142_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
        #expect(usage.balance.shifts.isEmpty)
    }
    
    @Test func keptSalaryEditedOrDeletedLaterMovesNothing() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        let differences: [Decimal?] = [nil, 0]
        try usage.planService.save(salary)
        try save(50_000, at: Fixture.moment("2026-11-07", 9), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-08", at: 10, in: usage)
        try save(50_000, at: Fixture.moment("2026-11-15", 9), in: usage)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        try usage.planService.delete(salary)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        var kept = try #require(usage.incomes.allSpends().first)
        kept.amount = 95_000
        kept.baseAmount = 95_000
        kept.day = Fixture.day("2026-11-06")
        try usage.incomes.save(kept)
        
        #expect(usage.incomes.spend(id: kept.id)?.keptPlanDay == "2026-11-05")
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        try usage.incomes.delete(kept)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(try await service.steps().map { $0.difference } == differences)
    }
    
    @Test func deletingOneOffSpendsAndIncomesKeepsTheSumAndTheHistory() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let spend = try usage.spend(1_000, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        let income = try usage.spend(2_000, on: "2026-11-04", kind: .income, createdAt: Fixture.moment("2026-11-04", 10))
        try save(51_500, at: Fixture.moment("2026-11-10", 9), in: usage)
        let coffee = try usage.spend(300, on: "2026-11-12", createdAt: Fixture.moment("2026-11-12", 10))
        let differences: [Decimal?] = [nil, 500]
        
        #expect(try await service.load(today: today).summary == balance(Decimal(51_200)))
        #expect(try await service.steps().map { $0.difference } == differences)
        
        try keeper.delete(spend, now: Fixture.moment("2026-11-20", 12))
        try keeper.delete(income, now: Fixture.moment("2026-11-20", 12))
        try keeper.delete(coffee, now: Fixture.moment("2026-11-20", 12))
        
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(try await service.load(today: today).summary == balance(Decimal(51_200)))
        #expect(try await service.steps().map { $0.difference } == differences)
        #expect(usage.balance.shifts.map { $0.record.amount }.sorted() == [Decimal(-1_000), Decimal(-300), Decimal(2_000)])
        #expect(try usage.reopened().balance.shifts.count == 3)
    }
    
    @Test func plainStoreDeletionOfAOneOffGivesItsSumBack() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let spend = try usage.spend(1_000, on: "2026-11-03")
        
        #expect(try await service.load(today: today).summary == balance(Decimal(49_000)))
        
        try usage.spends.delete(spend)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        #expect(usage.balance.shifts.isEmpty)
    }
    
    @Test func lockedPaymentDeletionChangesNothing() async throws {
        let usage = try Usage()
        let account = try freeAccount(isResolved: true, in: usage)
        let subscriptions = try threeSubscriptions(in: account.payments)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(account.payments.lockedPayments.map { $0.id } == [subscriptions[2].id])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        
        try account.keeper.delete(subscriptions[2], now: Fixture.moment("2026-11-20", 12))
        
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        #expect(usage.balance.shifts.isEmpty)
        #expect(account.payments.lockedPayments.isEmpty)
    }
    
    @Test func deletingAnOpenPaymentThatUnlocksAnotherKeepsTheSum() async throws {
        let usage = try Usage()
        let account = try freeAccount(isResolved: true, in: usage)
        let netflix = try threeSubscriptions(in: account.payments)[0]
        let start = try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try save(47_000, at: Fixture.moment("2026-11-18", 9), in: usage)
        let kept = BalanceShift(
            item: netflix.id,
            record: BalanceRecord(id: .shift(of: netflix.id, after: start.id), amount: 3_000, currencyCode: "RUB", day: start.day, createdAt: start.createdAt.addingTimeInterval(1))
        )
        
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        #expect(try await account.service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try account.keeper.delete(netflix, now: Fixture.moment("2026-11-20", 12))
        
        #expect(account.payments.payments.map { $0.name } == ["Spotify", "iCloud"])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        #expect(try await account.service.steps().map { $0.difference } == [nil, Decimal(0)])
        #expect(usage.balance.shifts == [kept])
        #expect(try await account.service.load(today: Fixture.day("2026-12-20")).summary == balance(Decimal(41_000)))
    }
    
    @Test func unknownPremiumStateKeepsOnlyTheDeletedPaymentsCharges() async throws {
        let usage = try Usage()
        let account = try freeAccount(isResolved: false, in: usage)
        let netflix = try threeSubscriptions(in: account.payments)[0]
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try save(47_000, at: Fixture.moment("2026-11-18", 9), in: usage)
        
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        #expect(try await account.service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try account.keeper.delete(netflix, now: Fixture.moment("2026-11-20", 12))
        
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-1_000)])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(47_000)))
        #expect(try await account.service.steps().map { $0.difference } == [nil, Decimal(4_000)])
    }
    
    @Test func premiumDeletionKeepsOnlyItsOwnCharges() async throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let netflix = try usage.payment("Netflix", 1_000, first: "2026-01-05", minutesAgo: 3)
        _ = try usage.payment("Spotify", 2_000, first: "2026-01-10", minutesAgo: 2)
        _ = try usage.payment("iCloud", 4_000, first: "2026-01-15", minutesAgo: 1)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(43_000)))
        
        try keeper.delete(netflix, now: Fixture.moment("2026-11-20", 12))
        
        #expect(try await service.load(today: today).summary == balance(Decimal(43_000)))
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-1_000)])
    }
    
    @Test func deletionWithoutBalanceRecordsLeavesNothing() throws {
        let usage = try Usage()
        let keeper = usage.balanceKeeper(service: usage.balanceService(currency: try Usage.currency()))
        let gym = try usage.payment("Фитнес", 1_000, first: "2026-01-05")
        
        try keeper.delete(gym, now: Fixture.moment("2026-11-20", 12))
        
        #expect(try usage.stack.count(of: BalanceEntity.self) == 0)
        #expect(usage.payments.payments.isEmpty)
    }
    
    @Test func failedAttachmentKeepsThePaymentAndTheBalance() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let gym = try usage.payment("Фитнес", 1_000, first: "2026-01-05")
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(throws: StoreFailure.unavailable) {
            try usage.payments.delete(gym) { throw StoreFailure.unavailable }
        }
        
        #expect(!usage.stack.context.hasChanges)
        #expect(usage.payments.payment(id: gym.id) != nil)
        #expect(try usage.stack.count(of: BalanceEntity.self) == 1)
        #expect(try usage.reopened().payments.payments.map { $0.id } == [gym.id])
        #expect(try await service.load(today: today).summary == balance(Decimal(49_000)))
    }
    
    @Test func newAdjustmentAfterADeletionStartsFromTheKeptSum() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-10")
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-01-05")
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        
        await service.refresh(today: december)
        let draft = service.newDraft()
        
        #expect(draft.amount == Decimal(49_201))
        
        try usage.balance.save(BalanceRecord(id: draft.id, amount: 49_201, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 15), calendar: Fixture.calendar))
        
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
    }
    
    @Test func switchingTheMainCurrencyConvertsTheKeptCharges() async throws {
        let usage = try Usage()
        let currency = try Usage.currency()
        let service = usage.balanceService(currency: currency)
        let keeper = usage.balanceKeeper(service: service)
        try save(45_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let gym = try usage.payment("Фитнес", 900, first: "2026-01-05")
        
        #expect(try await service.load(today: today).summary == balance(Decimal(44_100)))
        
        try keeper.delete(gym, now: Fixture.moment("2026-11-20", 12))
        
        #expect(try await service.load(today: today).summary == balance(Decimal(44_100)))
        
        currency.baseCode = "USD"
        
        #expect(try await service.load(today: today).summary == balance(Decimal(490)))
        
        currency.baseCode = "RUB"
        
        #expect(try await service.load(today: today).summary == balance(Decimal(44_100)))
    }
    
    @Test func shiftSleepsWhileItsPaymentExists() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let december = Fixture.day("2026-12-10")
        let start = try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-01-05")
        let kept = BalanceShift(
            item: netflix.id,
            record: BalanceRecord(id: .shift(of: netflix.id, after: start.id), amount: -799, currencyCode: "RUB", day: start.day, createdAt: start.createdAt.addingTimeInterval(1))
        )
        try usage.balance.stage([kept])
        try usage.stack.save()
        usage.balance.refresh()
        
        #expect(usage.balance.shifts == [kept])
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        
        try usage.payments.delete(netflix)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        
        try usage.payments.save(netflix)
        
        #expect(usage.payments.payment(id: netflix.id) != nil)
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
    }
    
    @Test func deletingAPaymentThatCameBackKeepsTheSum() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let january = Fixture.day("2027-01-06")
        let start = try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-05")
        let kept = BalanceShift(
            item: netflix.id,
            record: BalanceRecord(id: .shift(of: netflix.id, after: start.id), amount: -1_598, currencyCode: "RUB", day: start.day, createdAt: start.createdAt.addingTimeInterval(1))
        )
        
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        
        #expect(try await service.load(today: Fixture.day("2026-12-10")).summary == balance(Decimal(49_201)))
        
        try usage.payments.save(netflix)
        
        #expect(try await service.load(today: Fixture.day("2026-12-11")).summary == balance(Decimal(49_201)))
        #expect(try await service.load(today: january).summary == balance(Decimal(48_402)))
        
        try keeper.delete(netflix, now: Fixture.moment("2027-01-06", 12))
        
        #expect(usage.payments.payments.isEmpty)
        #expect(try await service.load(today: january).summary == balance(Decimal(48_402)))
        #expect(try await service.load(today: Fixture.day("2027-02-10")).summary == balance(Decimal(48_402)))
        #expect(usage.balance.shifts == [kept])
        #expect(try usage.reopened().balance.shifts == [kept])
    }
    
    @Test func deletingAPaymentThatCameBackKeepsEveryDifference() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let january = Fixture.day("2027-01-20")
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-05")
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        try usage.payments.save(netflix)
        try save(48_402, at: Fixture.moment("2027-01-10", 9), in: usage)
        
        #expect(try await service.load(today: january).summary == balance(Decimal(48_402)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try keeper.delete(netflix, now: Fixture.moment("2027-01-20", 12))
        
        #expect(try await service.load(today: january).summary == balance(Decimal(48_402)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-1_598)])
    }
    
    @Test func deletingAPaymentThatCameBackDropsItsOlderKeptAmounts() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-10")
        let january = Fixture.day("2027-01-06")
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let netflix = try usage.payment("Netflix", 799, first: "2026-11-05")
        let adjustment = try save(49_201, at: Fixture.moment("2026-11-20", 9), in: usage)
        
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-799), Decimal(-799)])
        #expect(try await service.load(today: december).summary == balance(Decimal(48_402)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try usage.balance.delete(adjustment)
        try usage.payments.save(netflix)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(48_402)))
        #expect(try await service.load(today: january).summary == balance(Decimal(47_603)))
        
        try keeper.delete(netflix, now: Fixture.moment("2027-01-06", 12))
        
        #expect(try await service.load(today: january).summary == balance(Decimal(47_603)))
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-2_397)])
        #expect(try usage.stack.count(of: BalanceEntity.self) == 2)
    }
    
    // MARK: - Import and deletion never move the balance
    
    @Test func importedSubscriptionChargesOnlyAfterItsImportDay() async throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        try importedPayment("Netflix", 799, first: "2026-12-05", on: "2026-12-02", in: usage.payments)
        try importedPayment("Spotify", 299, first: "2026-12-05", on: "2026-12-14", in: usage.payments)
        try importedPayment("iCloud", 99, first: "2026-12-14", on: "2026-12-14", in: usage.payments)
        
        #expect(try await service.load(today: Fixture.day("2026-12-14")).summary == balance(Decimal(49_201)))
        #expect(try await service.load(today: Fixture.day("2027-01-05")).summary == balance(Decimal(48_103)))
        #expect(try await service.load(today: Fixture.day("2027-01-14")).summary == balance(Decimal(48_004)))
    }
    
    @Test func markOnAnImportedPaymentsEarlierDateMovesNothing() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let light = try importedPayment("Свет", nil, first: "2026-12-03", on: "2026-12-14", in: usage.payments)
        try usage.payments.setPaidAmount(1_500, on: Fixture.day("2026-12-03"), of: light.id)
        try usage.payments.setPaidAmount(1_700, on: Fixture.day("2027-01-03"), of: light.id)
        
        #expect(try await service.load(today: Fixture.day("2026-12-20")).summary == balance(Decimal(50_000)))
        #expect(try await service.load(today: Fixture.day("2027-01-03")).summary == balance(Decimal(48_300)))
    }
    
    @Test func editingAnImportedRowMovesNothingAndRepeatingItCounts() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        var ids: [UUID] = []
        try await usage.spends.insert([imported(.spending, 300, on: "2026-11-12", at: Fixture.moment("2026-11-16", 10))]) { ids += $0 }
        let id = try #require(ids.first)
        var row = try #require(usage.spends.spend(id: id))
        
        row.amount = 3_000
        row.baseAmount = 3_000
        row.day = Fixture.day("2026-11-18")
        try usage.spends.save(row)
        
        #expect(usage.spends.spend(id: row.id)?.importDay == "2026-11-16")
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
        
        let copy = SpendEditor().repeated(row, now: Fixture.moment("2026-11-19", 12))
        try usage.spends.save(copy)
        
        #expect(copy.importDay == nil)
        #expect(try await service.load(today: today).summary == balance(Decimal(47_000)))
    }
    
    @Test func importedRowWithoutARateLeavesNothingOut() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-10", 9), in: usage)
        try await usage.spends.insert([imported(.spending, 300, on: "2026-11-12", at: Fixture.moment("2026-11-16", 10), code: "ZZZ")]) { _ in }
        
        #expect(try await service.load(today: today).summary == balance(Decimal(50_000)))
    }
    
    @Test func deleteImportKeepsWhatItsSubscriptionChargedAndEveryDifference() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-20")
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try importedPayment("Netflix", 799, first: "2026-12-05", on: "2026-12-02", in: usage.payments)
        try save(49_201, at: Fixture.moment("2026-12-10", 9), in: usage)
        
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try await keeper.delete(spendIDs: [], incomeIDs: [], paymentIDs: [netflix.id], now: Fixture.moment("2026-12-20", 12)) { _ in }
        
        #expect(usage.payments.payments.isEmpty)
        #expect(try await service.load(today: december).summary == balance(Decimal(49_201)))
        #expect(try await service.load(today: Fixture.day("2027-01-10")).summary == balance(Decimal(49_201)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        #expect(usage.balance.shifts.map { $0.record.amount } == [Decimal(-799)])
    }
    
    @Test func deleteImportLeavesWhatTheUserAlreadyDeletedAlone() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let december = Fixture.day("2026-12-20")
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try importedPayment("Netflix", 799, first: "2026-12-05", on: "2026-12-02", in: usage.payments)
        let spotify = try importedPayment("Spotify", 299, first: "2026-12-06", on: "2026-12-02", in: usage.payments)
        
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        let kept = usage.balance.shifts
        
        #expect(try await service.load(today: december).summary == balance(Decimal(48_902)))
        
        try await keeper.delete(spendIDs: [], incomeIDs: [], paymentIDs: [netflix.id, spotify.id], now: Fixture.moment("2026-12-20", 12)) { _ in }
        
        #expect(usage.payments.payments.isEmpty)
        #expect(try await service.load(today: december).summary == balance(Decimal(48_902)))
        #expect(usage.balance.shifts.filter { $0.item == netflix.id } == kept)
        #expect(usage.balance.shifts.count == 2)
    }
    
    @Test func deleteImportWithoutPremiumDeletesItsLockedPaymentsAndKeepsTheSum() async throws {
        let usage = try Usage()
        let account = try freeAccount(isResolved: true, in: usage)
        var gym = Fixture.payment(name: "Фитнес", amount: 1_000, first: "2026-01-05")
        gym.createdAt = Fixture.day("2026-01-01")
        try account.payments.save(gym)
        let netflix = try importedPayment("Netflix", 799, first: "2026-11-05", on: "2026-11-02", in: account.payments)
        let spotify = try importedPayment("Spotify", 299, first: "2026-11-06", on: "2026-11-03", in: account.payments)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(account.payments.lockedPayments.map { $0.id } == [spotify.id])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(48_201)))
        
        try await account.keeper.delete(spendIDs: [], incomeIDs: [], paymentIDs: [netflix.id, spotify.id], now: Fixture.moment("2026-11-20", 12)) { _ in }
        
        #expect(account.payments.payments.map { $0.id } == [gym.id])
        #expect(account.payments.lockedPayments.isEmpty)
        #expect(try await account.service.load(today: today).summary == balance(Decimal(48_201)))
        #expect(try await account.service.load(today: Fixture.day("2026-12-10")).summary == balance(Decimal(47_201)))
    }
    
    @Test func deleteImportThatUnlocksAPaymentKeepsTheSum() async throws {
        let usage = try Usage()
        let account = try freeAccount(isResolved: true, in: usage)
        var gym = Fixture.payment(name: "Фитнес", amount: 1_000, first: "2026-01-05")
        gym.createdAt = Fixture.day("2026-01-01")
        try account.payments.save(gym)
        let netflix = try importedPayment("Netflix", 799, first: "2026-11-05", on: "2026-11-02", in: account.payments)
        var rent = Fixture.payment(name: "Аренда", kind: .expense, amount: 30_000, first: "2026-01-07")
        rent.createdAt = Fixture.day("2026-11-10")
        try account.payments.save(rent)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        
        #expect(account.payments.lockedPayments.map { $0.id } == [rent.id])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(48_201)))
        
        try await account.keeper.delete(spendIDs: [], incomeIDs: [], paymentIDs: [netflix.id], now: Fixture.moment("2026-11-20", 12)) { _ in }
        
        #expect(account.payments.payments.map { $0.id } == [gym.id, rent.id])
        #expect(try await account.service.load(today: today).summary == balance(Decimal(48_201)))
        #expect(try await account.service.load(today: Fixture.day("2026-12-07")).summary == balance(Decimal(17_201)))
    }
    
    @Test func subscriptionImportedAgainAfterItsDeletionKeepsItsChargeEvenWhenLocked() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let screenshot = UUID.imported(file: "screenshot", row: "s/netflix")
        let again = UUID.importedAgain(screenshot)
        
        usage.purchases.testTier = .premium
        _ = try usage.payment("Свет", 0, first: "2026-01-03", minutesAgo: 2)
        _ = try usage.payment("Вода", 0, first: "2026-01-04", minutesAgo: 1)
        try save(50_000, at: Fixture.moment("2026-12-01", 9), in: usage)
        let netflix = try importedPayment("Netflix", 799, first: "2026-12-05", on: "2026-12-02", id: screenshot, in: usage.payments)
        
        #expect(try await service.load(today: Fixture.day("2026-12-10")).summary == balance(Decimal(49_201)))
        
        try keeper.delete(netflix, now: Fixture.moment("2026-12-10", 12))
        
        #expect(try await service.load(today: Fixture.day("2026-12-10")).summary == balance(Decimal(49_201)))
        
        try importedPayment("Netflix", 799, first: "2026-12-05", on: "2026-12-12", id: again, in: usage.payments)
        
        #expect(try await service.load(today: Fixture.day("2026-12-12")).summary == balance(Decimal(49_201)))
        usage.purchases.testTier = nil
        
        #expect(usage.payments.lockedPayments.map { $0.id } == [again])
        #expect(try await service.load(today: Fixture.day("2026-12-12")).summary == balance(Decimal(49_201)))
        
        let locked = try #require(usage.payments.lockedPayments.first)
        try keeper.delete(locked, now: Fixture.moment("2026-12-13", 12))
        
        #expect(usage.payments.lockedPayments.isEmpty)
        #expect(try await service.load(today: Fixture.day("2026-12-13")).summary == balance(Decimal(49_201)))
    }
    
    @Test func deletedReceiptKeepsTheSalaryAndMarkingItAgainCountsItOnce() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let salary = Fixture.plan("Зарплата", amount: 90_000, first: "2026-09-05")
        try usage.planService.save(salary)
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        try receive(salary, planned: "2026-11-05", on: "2026-11-05", at: 12, in: usage)
        let receipt = try #require(usage.incomes.allSpends().first)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(140_000)))
        
        try keeper.delete(receipt, now: Fixture.moment("2026-11-06", 12))
        
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(try await service.load(today: today).summary == balance(Decimal(140_000)))
        
        try receive(salary, planned: "2026-11-05", on: "2026-11-06", at: 13, in: usage)
        
        #expect(usage.incomes.allSpends().map { $0.id } == [receipt.id])
        #expect(usage.balance.shifts.count == 1)
        #expect(try await service.load(today: today).summary == balance(Decimal(140_000)))
    }
    
    @Test func bulkDeleteOfRecordsWithoutImportDaysKeepsTheirCountedRows() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let keeper = usage.balanceKeeper(service: service)
        let moment = Fixture.moment("2026-11-04", 10)
        let spends = [
            imported(.spending, 300, on: "2026-11-03", at: moment),
            imported(.spending, 400, on: "2026-10-20", at: moment),
            imported(.spending, 500, on: "2026-11-25", at: moment)
        ].map { row in
            var row = row
            row.importDay = nil
            return row
        }
        var salary = imported(.income, 2_000, on: "2026-11-12", at: moment)
        salary.importDay = nil
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        var spendIDs: [UUID] = []
        try await usage.spends.insert(spends) { spendIDs += $0 }
        try save(49_700, at: Fixture.moment("2026-11-10", 9), in: usage)
        var incomeIDs: [UUID] = []
        try await usage.incomes.insert([salary]) { incomeIDs += $0 }
        
        #expect(try await service.load(today: today).summary == balance(Decimal(51_700)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        
        try await keeper.delete(spendIDs: spendIDs, incomeIDs: incomeIDs, paymentIDs: [], now: Fixture.moment("2026-11-20", 12)) { _ in }
        
        #expect(usage.spends.allSpends().isEmpty)
        #expect(usage.incomes.allSpends().isEmpty)
        #expect(try await service.load(today: today).summary == balance(Decimal(51_700)))
        #expect(try await service.steps().map { $0.difference } == [nil, Decimal(0)])
        #expect(usage.balance.shifts.map { $0.record.amount }.sorted() == [Decimal(-300), Decimal(2_000)])
        #expect(try usage.reopened().balance.shifts.count == 2)
    }
    
    @Test func shiftOfASpendSleepsWhileTheSpendExists() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        let start = try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let coffee = try usage.spend(300, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        let kept = BalanceShift(
            item: coffee.id,
            record: BalanceRecord(id: .shift(of: coffee.id, after: start.id), amount: -300, currencyCode: "RUB", day: start.day, createdAt: start.createdAt.addingTimeInterval(1))
        )
        try usage.balance.stage([kept])
        try usage.stack.save()
        usage.balance.refresh()
        
        #expect(try await service.load(today: today).summary == balance(Decimal(49_700)))
        
        try usage.spends.delete(coffee)
        
        #expect(try await service.load(today: today).summary == balance(Decimal(49_700)))
    }
    
    @Test func spendDeletionWithoutBalanceRecordsOrBeforeTheBaseLeavesNothing() throws {
        let usage = try Usage()
        let keeper = usage.balanceKeeper(service: usage.balanceService(currency: try Usage.currency()))
        let early = try usage.spend(300, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        
        try keeper.delete(early, now: Fixture.moment("2026-11-04", 12))
        
        #expect(try usage.stack.count(of: BalanceEntity.self) == 0)
        
        let older = try usage.spend(500, on: "2026-11-02", createdAt: Fixture.moment("2026-11-02", 10))
        try save(50_000, at: Fixture.moment("2026-11-05", 9), in: usage)
        try keeper.delete(older, now: Fixture.moment("2026-11-06", 12))
        
        #expect(usage.balance.shifts.isEmpty)
        #expect(usage.spends.allSpends().isEmpty)
    }
    
    @Test func failedAttachmentKeepsTheSpendAndTheBalance() async throws {
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try save(50_000, at: Fixture.moment("2026-11-01", 9), in: usage)
        let coffee = try usage.spend(300, on: "2026-11-03", createdAt: Fixture.moment("2026-11-03", 10))
        
        #expect(throws: StoreFailure.unavailable) {
            try usage.spends.delete(coffee) { throw StoreFailure.unavailable }
        }
        
        #expect(usage.spends.spend(id: coffee.id) != nil)
        #expect(try await service.load(today: today).summary == balance(Decimal(49_700)))
    }
}
