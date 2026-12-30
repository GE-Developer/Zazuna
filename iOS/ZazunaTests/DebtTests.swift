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
    kind: DebtKind = .borrowed,
    amount: Decimal = 120_000,
    code: String = "RUB",
    due: String? = nil,
    minutesAgo: Double = 0
) -> Debt {
    Debt(
        name: name,
        kind: kind,
        category: .fitting(.mortgage, for: kind),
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
        
        #expect(calculator.monthlyNeed(of: loan, repaid: 60_000, today: today) == 5_000)
    }
    
    @Test func moneyLentHasNoMonthlyNeedEvenWithADueDate() {
        let loan = debt("Саша", kind: .lent, amount: 120_000, due: "2027-11-15")
        let today = Fixture.day("2026-11-15")
        
        #expect(calculator.status(of: loan, repaid: 60_000, today: today) == .repaying)
        #expect(calculator.left(of: loan, repaid: 60_000) == 60_000)
        #expect(calculator.monthlyNeed(of: loan, repaid: 60_000, today: today) == nil)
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
    
    @Test func repaidDebtsStartWithTheLatestRepaid() {
        let early = debt("Карта", amount: 100)
        let late = debt("Кредит", amount: 100)
        let middle = debt("Саша", amount: 100)
        let payments = [
            early.id: [payment(100, on: "2026-08-01")],
            late.id: [payment(50, on: "2026-07-01"), payment(50, on: "2026-11-01")],
            middle.id: [payment(100, on: "2026-10-01"), payment(20, on: "2026-11-20")]
        ]
        
        let sorted = calculator.sortedByRepayment([early, late, middle]) { payments[$0] ?? [] }
        
        #expect(sorted.map(\.name) == ["Кредит", "Саша", "Карта"])
    }
    
    @Test func oneDebtIsFree() {
        #expect(PremiumRules.canAddDebt(to: 0, isPremium: false))
        #expect(!PremiumRules.canAddDebt(to: 1, isPremium: false))
        #expect(PremiumRules.canAddDebt(to: 5, isPremium: true))
    }
}

struct DebtCategoryTests {
    @Test func aCategoryOfTheOtherSideBecomesOther() {
        #expect(DebtCategory.fitting(.mortgage, for: .borrowed) == .mortgage)
        #expect(DebtCategory.fitting(.mortgage, for: .lent) == .other)
        #expect(DebtCategory.fitting(.deposit, for: .lent) == .deposit)
        #expect(DebtCategory.fitting(.deposit, for: .borrowed) == .other)
        #expect(DebtKind.allCases.allSatisfy { DebtCategory.fitting(.personal, for: $0) == .personal })
    }
    
    @Test(arguments: DebtKind.allCases)
    func aNewDebtStartsWithACategoryOfItsSide(kind: DebtKind) {
        #expect(DebtCategory.choices(for: kind).contains(.preferred(for: kind)))
        #expect(DebtCategory.choices(for: kind).last == .other)
    }
}

@MainActor
struct DebtItemFactoryTests {
    private let today = Fixture.day("2026-11-28")
    
    @Test func theRowNamesItsSideOnlyWhereBothSidesMeet() throws {
        let usage = try Usage()
        
        usage.run {
            let factory = DebtItemFactory()
            let loan = debt("Саша", kind: .lent)
            let plain = factory.item(for: loan, repaid: 0, today: today)
            let named = factory.item(for: loan, repaid: 0, today: today, namesSide: true)
            
            #expect(plain.subtitle == L10n("Debts.due.none"))
            #expect(!plain.accessibilityLabel.contains(DebtKind.lent.title))
            #expect(named.subtitle == DebtKind.lent.title + "\n" + L10n("Debts.due.none"))
            #expect(named.accessibilityLabel.hasSuffix(DebtKind.lent.title + ", " + L10n("Debts.due.none")))
        }
    }
    
    @Test func aNamedSideTakesThePlaceOfTheMonthlyNeed() throws {
        let usage = try Usage()
        
        usage.run {
            let factory = DebtItemFactory()
            let pace = PaceFormatter()
            let due = Fixture.day("2027-11-15")
            let loan = debt("Кредит", due: "2027-11-15")
            let plain = factory.item(for: loan, repaid: 60_000, today: today)
            let named = factory.item(for: loan, repaid: 60_000, today: today, namesSide: true)
            
            #expect(plain.subtitle == pace.line(monthly: 5_000, code: "RUB", due: due, today: today))
            #expect(named.subtitle == DebtKind.borrowed.title + "\n" + pace.due(due, today: today))
            #expect(named.monthlyNeed == 5_000)
        }
    }
    
    @Test func whatIsLeftIsSaidInTheWordsOfItsSide() throws {
        let usage = try Usage()
        
        usage.run {
            let factory = DebtItemFactory()
            let borrowed = factory.item(for: debt(), repaid: 0, today: today)
            let lent = factory.item(for: debt(kind: .lent), repaid: 0, today: today)
            
            #expect(borrowed.accessibilityLabel.contains(L10n("Debts.left")))
            #expect(lent.accessibilityLabel.contains(L10n("Debts.Lent.left")))
            #expect(!lent.accessibilityLabel.contains(L10n("Debts.left")))
        }
    }
}

@MainActor
struct DebtStoreTests {
    private let stack = CoreDataStack(storeURL: URL(fileURLWithPath: "/dev/null"))
    
    @Test func debtSurvivesAReloadWithAllFields() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        var loan = debt(due: "2030-05-01")
        loan.category = .carLoan
        loan.note = "Банк"
        try store.save(loan)
        
        let loaded = try #require(DebtStore(stack: stack, purchases: Fixture.purchases()).debt(id: loan.id))
        
        #expect(loaded.name == "Ипотека")
        #expect(loaded.category == .carLoan)
        #expect(loaded.amount == 120_000)
        #expect(loaded.currencyCode == "RUB")
        #expect(loaded.dueDate == Fixture.day("2030-05-01"))
        #expect(loaded.note == "Банк")
    }
    
    @Test func moneyLentStaysOnItsSideAfterAReload() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        var deposit = debt("Залог", kind: .lent)
        deposit.category = .deposit
        try store.save(deposit)
        
        let loaded = try #require(DebtStore(stack: stack, purchases: Fixture.purchases()).debt(id: deposit.id))
        
        #expect(loaded.kind == .lent)
        #expect(loaded.category == .deposit)
    }
    
    @Test func aStoredCategoryOfTheOtherSideReadsAsOther() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt("Саша", kind: .lent)
        try store.save(loan)
        let entity = try #require(try stack.first(DebtEntity.self, id: loan.id))
        entity.category = DebtCategory.mortgage.rawValue
        try stack.save()
        
        #expect(DebtStore(stack: stack, purchases: Fixture.purchases()).debt(id: loan.id)?.category == .other)
    }
    
    @Test(arguments: [nil, "gift"])
    func aDebtWithoutAKnownSideReadsAsBorrowed(stored: String?) throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt("Саша", kind: .lent)
        try store.save(loan)
        let entity = try #require(try stack.first(DebtEntity.self, id: loan.id))
        entity.kind = stored
        try stack.save()
        
        #expect(DebtStore(stack: stack, purchases: Fixture.purchases()).debt(id: loan.id)?.kind == .borrowed)
    }
    
    @Test func eachSideKnowsWhetherItHasDebts() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt("Саша", kind: .lent)
        try store.save(loan)
        
        #expect(store.hasDebts(.lent))
        #expect(!store.hasDebts(.borrowed))
        
        var moved = loan
        moved.kind = .borrowed
        try store.save(moved)
        
        #expect(!store.hasDebts(.lent))
        #expect(store.hasDebts(.borrowed))
    }
    
    @Test func bothSidesShareOneRowOfColours() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let mortgage = debt("Ипотека", minutesAgo: 4)
        let sasha = debt("Саша", kind: .lent, minutesAgo: 3)
        let card = debt("Карта", minutesAgo: 2)
        let anna = debt("Аня", kind: .lent, minutesAgo: 1)
        try [mortgage, sasha, card, anna].forEach { try store.save($0) }
        
        #expect([mortgage, sasha, card, anna].map { store.color(of: $0) } == [.goal(0), .goal(1), .goal(2), .goal(3)])
        #expect(DebtKind.allCases.map { store.color(of: debt(kind: $0)) } == [.goal(4), .goal(4)])
    }
    
    @Test func openEndedDebtStaysWithoutDueDate() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt()
        try store.save(loan)
        
        #expect(DebtStore(stack: stack, purchases: Fixture.purchases()).debt(id: loan.id)?.dueDate == nil)
    }
    
    @Test func initialRepaymentBecomesTheFirstPayment() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt()
        try store.save(loan, initial: payment(20_000, debtID: loan.id))
        
        #expect(store.payments(of: loan.id).map(\.amount) == [20_000])
        #expect(store.repaid(of: loan.id) == 20_000)
        #expect(store.hasPayments(loan.id))
    }
    
    @Test func repaidDebtKeepsItsCurrencyAgainstAProposal() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt(code: "GEL")
        var proposal = loan
        proposal.name = "Кредит"
        proposal.currencyCode = "USD"
        try store.save(loan)
        
        #expect(store.keepingRepaidCurrency(proposal) == proposal)
        
        try store.save(payment(500, debtID: loan.id, code: "GEL"))
        let kept = store.keepingRepaidCurrency(proposal)
        
        #expect(kept.currencyCode == "GEL")
        #expect(kept.name == "Кредит")
        #expect(store.keepingRepaidCurrency(debt(code: "USD")).currencyCode == "USD")
    }
    
    @Test func repaidDebtLeavesTheLimitAndUnlocksTheNextOne() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let first = debt("Первый", amount: 10_000, minutesAgo: 2)
        let second = debt("Второй", amount: 5_000, minutesAgo: 1)
        try store.save(first)
        try store.save(second)
        
        #expect(store.activeDebts.map(\.id) == [first.id])
        #expect(store.lockedDebts.map(\.id) == [second.id])
        #expect(!store.canAdd)
        
        try store.save(payment(10_000, debtID: first.id))
        
        #expect(store.repaidDebts.map(\.id) == [first.id])
        #expect(store.activeDebts.map(\.id) == [second.id])
        #expect(store.lockedDebts.isEmpty)
        #expect(store.debt(id: first.id) != nil)
    }
    
    @Test func lockedDebtHidesItsRepayments() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let first = debt("Первый", minutesAgo: 2)
        let second = debt("Второй", minutesAgo: 1)
        try store.save(first)
        try store.save(second, initial: payment(1_000, debtID: second.id))
        
        #expect(store.debt(id: second.id) == nil)
        #expect(store.payments(of: second.id).isEmpty)
        #expect(store.repaid(of: second.id) == 1_000)
    }
    
    @Test func reopeningARepaidDebtNeedsAFreeSlot() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let old = debt("Старый", amount: 1_000, minutesAgo: 2)
        let current = debt("Текущий", amount: 5_000, minutesAgo: 1)
        try store.save(old, initial: payment(1_000, debtID: old.id))
        try store.save(current)
        
        #expect(store.isRepaid(old.id))
        #expect(store.activeDebts.map(\.id) == [current.id])
        #expect(!store.canAdd)
        #expect(store.reopens(old, repaid: 500))
        #expect(!store.reopens(old, repaid: 1_000))
        #expect(!store.reopens(current, repaid: 0))
        
        var raised = old
        raised.amount = 2_000
        #expect(store.reopens(raised, repaid: 1_000))
    }
    
    @Test func editingAndDeletingARepayment() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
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
    
    @Test func sumsAndSidesFollowEveryChange() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt(amount: 1_000)
        let first = payment(400, debtID: loan.id)
        let second = payment(600, debtID: loan.id)
        try store.save(loan, initial: first)
        
        #expect(store.repaid(of: loan.id) == 400)
        #expect(store.activeDebts.map(\.id) == [loan.id])
        #expect(store.repaidDebts.isEmpty)
        
        try store.save(second)
        
        #expect(store.repaid(of: loan.id) == 1_000)
        #expect(store.activeDebts.isEmpty)
        #expect(store.repaidDebts.map(\.id) == [loan.id])
        #expect(DebtStore(stack: stack, purchases: Fixture.purchases()).repaidDebts.map(\.id) == [loan.id])
        
        try store.delete(second)
        
        #expect(store.repaid(of: loan.id) == 400)
        #expect(store.activeDebts.map(\.id) == [loan.id])
        #expect(store.repaidDebts.isEmpty)
        
        try store.delete(loan)
        
        #expect(store.repaid(of: loan.id) == 0)
        #expect(store.debts.isEmpty)
    }
    
    @Test func deletingADebtDeletesItsRepayments() throws {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        let loan = debt()
        try store.save(loan, initial: payment(1_000, debtID: loan.id))
        try store.save(payment(2_000, debtID: loan.id))
        
        try store.delete(loan)
        
        #expect(store.debt(id: loan.id) == nil)
        #expect(try stack.count(of: DebtEntity.self) == 0)
        #expect(try stack.count(of: DebtPaymentEntity.self) == 0)
    }
    
    @Test func repaymentOfAMissingDebtIsRejected() {
        let store = DebtStore(stack: stack, purchases: Fixture.purchases())
        
        #expect(throws: CocoaError.self) { try store.save(payment(1_000)) }
    }
}

@MainActor
struct DebtExportTests {
    @Test func csvHasOneRowPerDebtWithWhatIsLeft() async throws {
        let loan = debt(amount: 100_000, due: "2030-01-01")
        let file = DebtExporter().file(for: [loan], today: Fixture.day("2026-11-30")) { _ in [payment(25_000, debtID: loan.id)] }
        let rows = try await file.text().components(separatedBy: "\r\n").filter { !$0.isEmpty }
        let builder = CSVBuilder()
        
        #expect(rows.count == 2)
        #expect(rows[1].contains("Ипотека"))
        #expect(rows[1].contains(builder.number(75_000)))
        #expect(rows[1].contains("2030-01-01"))
    }
    
    @Test func csvNamesTheSideAndPutsWhatIsOwedByTheUserFirst() async throws {
        let debts = [debt("Саша", kind: .lent), debt("Ипотека"), debt("Аня", kind: .lent), debt("Карта")]
        let file = DebtExporter().file(for: debts, today: Fixture.day("2026-11-30")) { _ in [] }
        let rows = CSV.rows(try await file.text())
        
        #expect(rows[0][1] == L10n("Ledger.kind"))
        #expect(rows.dropFirst().map { $0[0] } == ["Ипотека", "Карта", "Саша", "Аня"])
        #expect(rows.dropFirst().map { $0[1] } == [DebtKind.borrowed, .borrowed, .lent, .lent].map { $0.title })
    }
}
