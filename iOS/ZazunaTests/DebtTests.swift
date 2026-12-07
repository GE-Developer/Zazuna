//
//  DebtTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import CoreData
import Foundation
import Testing

@MainActor
private func debt(
    _ name: String = "Ипотека",
    amount: Decimal = 120_000,
    code: String = "RUB",
    due: String? = nil,
    minutesAgo: Double = 0
) -> Debt {
    Debt(
        name: name,
        category: .mortgage,
        amount: amount,
        currencyCode: code,
        dueDate: due.map(Fixture.day),
        createdAt: Date(timeIntervalSinceNow: -minutesAgo * 60)
    )
}

@MainActor
private func payment(_ amount: Decimal, on day: String = "2026-11-20", debtID: UUID = UUID(), code: String = "RUB") -> DebtPayment {
    DebtPayment(debtID: debtID, amount: amount, currencyCode: code, day: Fixture.day(day))
}

@MainActor
struct DebtCalculatorTests {
    private let calculator = DebtCalculator()

    @Test func leftIsTheAmountMinusRepayments() {
        let loan = debt(amount: 100_000)
        let repaid = calculator.repaid(by: [payment(30_000), payment(20_000)])

        #expect(repaid == 50_000)
        #expect(calculator.left(of: loan, repaid: repaid) == 50_000)
        #expect(calculator.leftShare(of: loan, repaid: repaid) == 0.5)
        #expect(calculator.leftShare(of: loan, repaid: 75_000) == 0.25)
    }

    @Test func fullyRepaidDebtIsNeverOverdue() {
        let loan = debt(amount: 100_000, due: "2026-01-01")
        let today = Fixture.day("2026-11-30")

        #expect(calculator.status(of: loan, repaid: 100_000, today: today) == .repaid)
        #expect(calculator.left(of: loan, repaid: 100_000) == 0)
        #expect(!calculator.isOverdue(loan, repaid: 100_000, today: today))
    }

    @Test func debtPastItsDueDateIsOverdueAndHasNoPace() {
        let loan = debt(amount: 100_000, due: "2026-10-31")
        let today = Fixture.day("2026-11-30")

        #expect(calculator.status(of: loan, repaid: 40_000, today: today) == .overdue)
        #expect(calculator.monthlyNeed(of: loan, repaid: 40_000, today: today) == nil)
    }

    @Test func openEndedDebtHasNoMonthlyNeed() {
        let loan = debt(amount: 100_000)
        let today = Fixture.day("2026-11-30")

        #expect(calculator.status(of: loan, repaid: 0, today: today) == .repaying)
        #expect(calculator.monthlyNeed(of: loan, repaid: 0, today: today) == nil)
    }

    @Test func monthlyNeedSpreadsWhatIsLeftUntilTheDueDate() {
        let loan = debt(amount: 120_000, due: "2027-11-15")
        let today = Fixture.day("2026-11-15")

        #expect(calculator.monthCount(until: Fixture.day("2027-11-15"), today: today) == 12)
        #expect(calculator.monthlyNeed(of: loan, repaid: 60_000, today: today) == 5_000)
    }

    @Test func repaidDayIsTheDayTheRepaymentsReachedTheAmount() {
        let loan = debt(amount: 100_000)
        let payments = [payment(1, on: "2026-11-01"), payment(60_000, on: "2026-09-01"), payment(40_000, on: "2026-10-05")]

        #expect(calculator.repaidDay(of: loan, payments: payments) == Fixture.day("2026-10-05"))
        #expect(calculator.repaidDay(of: loan, payments: [payment(10, on: "2026-09-01")]) == nil)
    }

    @Test func overdueDebtsComeFirstThenByDueDateThenOpenEnded() {
        let today = Fixture.day("2026-11-30")
        let late = debt("Карта", due: "2026-11-01")
        let soon = debt("Кредит", due: "2027-01-01")
        let later = debt("Ипотека", due: "2040-01-01")
        let open = debt("Саша")

        let sorted = calculator.sorted([open, later, soon, late], repaid: [:], today: today)

        #expect(sorted.map(\.name) == ["Карта", "Кредит", "Ипотека", "Саша"])
    }

    @Test func oneDebtIsFree() {
        #expect(PremiumRules.canAddDebt(to: 0, isPremium: false))
        #expect(!PremiumRules.canAddDebt(to: 1, isPremium: false))
        #expect(PremiumRules.canAddDebt(to: 5, isPremium: true))
    }
}

@MainActor
struct DebtStoreTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))

    private func count(_ entity: String) throws -> Int {
        try stack.context.count(for: NSFetchRequest<NSManagedObject>(entityName: entity))
    }

    @Test func debtSurvivesAReloadWithAllFields() throws {
        let store = DebtStore(stack: stack)
        var loan = debt(due: "2030-05-01")
        loan.category = .carLoan
        loan.note = "Банк"
        try store.save(loan)

        let loaded = try #require(DebtStore(stack: stack).debt(id: loan.id))

        #expect(loaded.name == "Ипотека")
        #expect(loaded.category == .carLoan)
        #expect(loaded.amount == 120_000)
        #expect(loaded.currencyCode == "RUB")
        #expect(loaded.dueDate == Fixture.day("2030-05-01"))
        #expect(loaded.note == "Банк")
    }

    @Test func openEndedDebtStaysWithoutDueDate() throws {
        let store = DebtStore(stack: stack)
        let loan = debt()
        try store.save(loan)

        #expect(DebtStore(stack: stack).debt(id: loan.id)?.dueDate == nil)
    }

    @Test func initialRepaymentBecomesTheFirstPayment() throws {
        let store = DebtStore(stack: stack)
        let loan = debt()
        try store.save(loan, initial: payment(20_000, debtID: loan.id))

        #expect(store.payments(of: loan.id).map(\.amount) == [20_000])
        #expect(store.repaid(of: loan.id) == 20_000)
        #expect(store.hasPayments(loan.id))
    }

    @Test func repaidDebtLeavesTheLimitAndUnlocksTheNextOne() throws {
        let store = DebtStore(stack: stack)
        let first = debt("Первый", amount: 10_000, minutesAgo: 2)
        let second = debt("Второй", amount: 5_000, minutesAgo: 1)
        try store.save(first)
        try store.save(second)

        #expect(store.activeDebts.map(\.id) == [first.id])
        #expect(store.lockedDebts.map(\.id) == [second.id])
        #expect(!store.canAdd(isPremium: false))

        try store.save(payment(10_000, debtID: first.id))

        #expect(store.repaidDebts.map(\.id) == [first.id])
        #expect(store.activeDebts.map(\.id) == [second.id])
        #expect(store.lockedDebts.isEmpty)
        #expect(store.debt(id: first.id) != nil)
    }

    @Test func lockedDebtHidesItsRepayments() throws {
        let store = DebtStore(stack: stack)
        let first = debt("Первый", minutesAgo: 2)
        let second = debt("Второй", minutesAgo: 1)
        try store.save(first)
        try store.save(second, initial: payment(1_000, debtID: second.id))

        #expect(store.debt(id: second.id) == nil)
        #expect(store.payments(of: second.id).isEmpty)
        #expect(store.repaid(of: second.id) == 1_000)
    }

    @Test func reopeningARepaidDebtNeedsAFreeSlot() throws {
        let store = DebtStore(stack: stack)
        let old = debt("Старый", amount: 1_000, minutesAgo: 2)
        let current = debt("Текущий", amount: 5_000, minutesAgo: 1)
        try store.save(old, initial: payment(1_000, debtID: old.id))
        try store.save(current)
        
        #expect(store.isRepaid(old.id))
        #expect(store.activeDebts.map(\.id) == [current.id])
        #expect(!store.canAdd(isPremium: false))
        #expect(store.reopens(old, repaid: 500))
        #expect(!store.reopens(old, repaid: 1_000))
        #expect(!store.reopens(current, repaid: 0))
        
        var raised = old
        raised.amount = 2_000
        #expect(store.reopens(raised, repaid: 1_000))
    }
    
    @Test func editingAndDeletingARepayment() throws {
        let store = DebtStore(stack: stack)
        let loan = debt()
        var first = payment(1_000, debtID: loan.id)
        try store.save(loan, initial: first)

        first.amount = 1_500
        try store.save(first)
        #expect(store.repaid(of: loan.id) == 1_500)
        #expect(store.payment(id: first.id)?.amount == 1_500)

        try store.delete(first)
        #expect(store.payments(of: loan.id).isEmpty)
        #expect(store.payment(id: first.id) == nil)
    }

    @Test func deletingADebtDeletesItsRepayments() throws {
        let store = DebtStore(stack: stack)
        let loan = debt()
        try store.save(loan, initial: payment(1_000, debtID: loan.id))
        try store.save(payment(2_000, debtID: loan.id))

        try store.delete(loan)

        #expect(store.debt(id: loan.id) == nil)
        #expect(try count("DebtEntity") == 0)
        #expect(try count("DebtPaymentEntity") == 0)
    }

    @Test func repaymentOfAMissingDebtIsRejected() {
        let store = DebtStore(stack: stack)

        #expect(throws: CocoaError.self) { try store.save(payment(1_000)) }
    }
}

@MainActor
struct DebtExportTests {
    @Test func csvHasOneRowPerDebtWithWhatIsLeft() {
        let loan = debt(amount: 100_000, due: "2030-01-01")
        let file = DebtExporter().file(for: [loan], today: Fixture.day("2026-11-30")) { _ in [payment(25_000, debtID: loan.id)] }
        let rows = file.text.components(separatedBy: "\r\n").filter { !$0.isEmpty }
        let builder = CSVBuilder()

        #expect(rows.count == 2)
        #expect(rows[1].contains("Ипотека"))
        #expect(rows[1].contains(builder.number(75_000)))
        #expect(rows[1].contains("2030-01-01"))
    }
}

@MainActor
struct AssetWithoutValueTests {
    @Test func assetWithoutValueIsKeptAndLeftOutOfTotals() throws {
        let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
        let store = AssetStore(stack: stack)
        let car = Asset(name: "Машина", amount: nil, currencyCode: "RUB", category: .vehicles)
        let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
        try store.save(car)

        let loaded = try #require(AssetStore(stack: stack).asset(id: car.id))
        let summary = AssetCalculator().summary(of: [car, flat], convert: Fixture.sameCurrency)

        #expect(loaded.amount == nil)
        #expect(summary.amount == 1_000_000)
        #expect(summary.excludedCount == 0)
        #expect(AssetCalculator().sorted([car, flat], convert: Fixture.sameCurrency).map(\.name) == ["Квартира", "Машина"])
    }

    @Test func upkeepIsShownForAnAssetWithoutValue() {
        let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
        let today = Fixture.day("2026-11-27")
        let upkeep = calculator.trend(of: [Fixture.entry(.expense, 4_000, on: "2026-11-27")], value: nil, code: "RUB", today: today, exchange: Fixture.exchange)
        let income = calculator.trend(of: [Fixture.entry(.income, 100, on: "2026-11-01")], value: nil, code: "RUB", today: today, exchange: Fixture.exchange)
        
        #expect(upkeep == .ownership(monthly: 4_000, excludedCount: 0))
        #expect(income == nil)
    }
    
    @Test func assetWithoutRateIsStillCountedAsExcluded() {
        let flat = Asset(name: "Квартира", amount: 100_000, currencyCode: "EUR", category: .realEstate)
        let summary = AssetCalculator().summary(of: [flat], convert: { _, _ in nil })

        #expect(summary.excludedCount == 1)
    }
}
