//
//  CardRowFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CardRowFactoryTests {
    // MARK: - What opens
    
    @Test func everyRowOpensItsOwnRecordAndAMissingOneOpensNothing() throws {
        let usage = try Usage()
        let plan = Fixture.plan()
        let salary = try #require(usage.categories.categories.first { $0.kind == .income })
        let coffee = try usage.spend(350, on: "2026-11-20", note: "Кофе")
        let gift = try usage.spend(5_000, on: "2026-11-20", note: "Подарок", kind: .income)
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let trip = try usage.goal("Отпуск", saved: 1_000)
        let loan = try usage.debt("Кредит", 9_000, repaid: 500)
        let flat = try usage.asset("Квартира", 100)
        let rent = Fixture.entry(.income, 700, assetID: flat.id)
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", day: Fixture.day("2026-11-01"), createdAt: Fixture.moment("2026-11-01", 9))
        try usage.plans.save(plan)
        try usage.entries.save(rent)
        try usage.balance.save(start)
        let move = try #require(usage.moves.moves(of: trip.id).first)
        let repayment = try #require(usage.debts.payments(of: loan.id).first)
        let refs: [TargetRef] = [
            .spend(coffee.id), .income(gift.id), .payment(netflix.id), .charge(payment: netflix.id, day: "2026-11-05"),
            .plan(plan.id), .expected(plan: plan.id, day: "2026-11-05"), .goal(trip.id), .goalMove(move.id),
            .debt(loan.id), .repayment(repayment.id), .asset(flat.id), .ledgerEntry(rent.id),
            .balanceRecord(start.id), .category(salary.id)
        ]
        let gone: [TargetRef] = [
            .spend(UUID()), .income(UUID()), .payment(UUID()), .charge(payment: UUID(), day: "2026-11-05"),
            .plan(UUID()), .expected(plan: UUID(), day: "2026-11-05"), .goal(UUID()), .goalMove(UUID()),
            .debt(UUID()), .repayment(UUID()), .asset(UUID()), .ledgerEntry(UUID()),
            .balanceRecord(UUID()), .category(UUID())
        ]
        
        let items = usage.run { usage.cardRows().items(for: refs) }
        let missing = usage.run { usage.cardRows().items(for: gone) }
        
        #expect(items.map(\.openedRef) == refs)
        #expect(items.map(\.id) == Array(refs.indices))
        #expect(items.allSatisfy { !$0.isDeleted })
        #expect(missing.map(\.ref) == gone)
        #expect(missing.allSatisfy { $0.isDeleted && $0.openedRef == nil })
    }
    
    @Test func aRecordOverTheFreeLimitIsLockedAndNotDeleted() throws {
        let usage = try Usage.premium()
        _ = try usage.payment("Netflix", 799, first: "2026-10-05", minutesAgo: 3)
        _ = try usage.payment("Spotify", 199, first: "2026-10-05", minutesAgo: 2)
        let rent = try usage.payment("Аренда", 40_000, kind: .expense, first: "2026-10-05")
        _ = try usage.goal("Отпуск", target: 60_000, minutesAgo: 1)
        let car = try usage.goal("Машина", target: 900_000, saved: 5_000)
        _ = try usage.debt("Банк", 5_000, minutesAgo: 1)
        let anna = try usage.debt("Анна", 300, kind: .lent, repaid: 100)
        _ = try usage.asset("Квартира", 100, minutesAgo: 1)
        let garage = try usage.asset("Гараж", 50)
        let fee = Fixture.entry(.expense, 700, assetID: garage.id)
        try usage.entries.save(fee)
        let refs: [TargetRef] = [
            .payment(rent.id), .charge(payment: rent.id, day: "2026-11-05"),
            .goal(car.id), .goalMove(try #require(usage.moves.moves(of: car.id).first).id),
            .debt(anna.id), .repayment(try #require(usage.debts.payments(of: anna.id).first).id),
            .asset(garage.id), .ledgerEntry(fee.id)
        ]
        let kinds: [LockedKind] = [.payments, .payments, .goals, .goals, .debts, .debts, .assets, .assets]
        
        let open = usage.run { usage.cardRows().items(for: refs) }
        let wasLocked = usage.run { refs.contains { RecordReader().isLocked($0) } }
        usage.purchases.testTier = .free
        let locked = usage.run { usage.cardRows().items(for: refs) }
        let isLocked = usage.run { refs.allSatisfy { RecordReader().isLocked($0) } }
        
        #expect(!wasLocked)
        #expect(open.allSatisfy { !$0.isLocked && !$0.isDeleted })
        #expect(isLocked)
        #expect(locked.allSatisfy { $0.isLocked && !$0.isDeleted })
        #expect(locked.map(\.name) == kinds.map(\.rowTitle))
        #expect(locked.map(\.openedRef) == refs)
    }
    
    @Test func anExpectedRowBecomesItsReceiptOnceTheIncomeIsMarked() throws {
        let usage = try Usage()
        let plan = Fixture.plan()
        try usage.plans.save(plan)
        let ref = TargetRef.expected(plan: plan.id, day: "2026-11-05")
        
        #expect(usage.run { usage.cardRows().item(for: ref).openedRef } == ref)
        
        let receipt = try usage.receive(plan, planned: "2026-11-05")
        let item = usage.run { usage.cardRows().item(for: ref) }
        
        #expect(item.openedRef == .income(receipt.id))
        #expect(item.name == "Зарплата")
    }
    
    // MARK: - Subtitles
    
    @Test func aChargeShowsWhatWasPaidAndThePriceOfItsOwnDay() throws {
        let usage = try Usage()
        var netflix = Fixture.payment(amount: 799, first: "2026-09-05")
        netflix.pastPrices = [PastPrice(amount: 599, end: Fixture.day("2026-10-20"))]
        try usage.payments.save(netflix)
        try usage.payments.setPaidAmount(950, on: Fixture.day("2026-11-05"), of: netflix.id)
        let days = ["2026-10-05", "2026-11-05", "2026-12-05"]
        
        usage.run {
            let items = usage.cardRows().items(for: days.map { .charge(payment: netflix.id, day: $0) })
            let shown = items.map { charge(of: $0) }
            let formatters = Formatters.current
            let paidText = String(format: L10n("PaidAmount.paid"), formatters.incomeDates.dayText(Fixture.day("2026-11-05"), today: Usage.now))
            
            #expect(shown.map { $0?.item.amount } == [599, 950, 799].map { formatters.money.strings($0, code: "RUB") })
            #expect(shown.map { $0?.item.dueDate } == days.map { Fixture.day($0) })
            #expect(shown.map { $0?.subtitle } == [
                formatters.dates.dayTitle(Fixture.day("2026-10-05"), today: Usage.now),
                paidText,
                formatters.dates.dayTitle(Fixture.day("2026-12-05"), today: Usage.now)
            ])
        }
    }
    
    @Test func aSpendIsDatedAndAChildRecordNamesItsParentOnlyOutsideItsCard() throws {
        let usage = try Usage()
        let coffee = try usage.spend(350, on: "2026-11-27", note: "Кофе")
        let trip = try usage.goal("Отпуск", saved: 1_000)
        let loan = try usage.debt("Кредит", 9_000, repaid: 500)
        let flat = try usage.asset("Квартира", 100)
        let rent = Fixture.entry(.income, 700, on: "2026-11-01", assetID: flat.id)
        try usage.entries.save(rent)
        let move = try #require(usage.moves.moves(of: trip.id).first)
        let repayment = try #require(usage.debts.payments(of: loan.id).first)
        let refs: [TargetRef] = [.goalMove(move.id), .repayment(repayment.id), .ledgerEntry(rent.id)]
        let parents: [TargetRef] = [.goal(trip.id), .debt(loan.id), .asset(flat.id)]
        
        usage.run {
            let rows = usage.cardRows()
            let first = Formatters.current.dates.dayTitle(Fixture.day("2026-11-01"), today: Usage.now)
            let inside = zip(refs, parents).map { ref, parent in rows.detailItems(for: [ref], of: parent).first.flatMap { subtitle(of: $0) } }
            
            #expect(subtitle(of: rows.item(for: .spend(coffee.id))) == L10n("Spends.yesterday"))
            #expect(rows.items(for: refs).map { subtitle(of: $0) } == [
                String(format: L10n("Income.when"), "Отпуск", first),
                DebtKind.borrowed.title + "\n" + String(format: L10n("Income.when"), "Кредит", first),
                String(format: L10n("Income.when"), "Квартира", first)
            ])
            #expect(inside == [first, first, first])
        }
    }
    
    @Test func aDebtSaysWhoOwesOnlyOutsideItsList() throws {
        let usage = try Usage()
        let anna = try usage.debt("Анна", 300, kind: .lent)
        let refs = [TargetRef.debt(anna.id)]
        
        usage.run {
            let rows = usage.cardRows()
            
            #expect(rows.items(for: refs).map { subtitle(of: $0) } == [DebtKind.lent.title + "\n" + L10n("Debts.due.none")])
            #expect(rows.items(for: refs, namesParent: false).map { subtitle(of: $0) } == [L10n("Debts.due.none")])
        }
    }
    
    @Test func onlyTheFirstBalanceRecordIsTheStart() throws {
        let usage = try Usage()
        let start = BalanceRecord(amount: 50_000, currencyCode: "RUB", day: Fixture.day("2026-11-01"), createdAt: Fixture.moment("2026-11-01", 9))
        let correction = BalanceRecord(amount: 45_000, currencyCode: "RUB", day: Fixture.day("2026-11-10"), createdAt: Fixture.moment("2026-11-10", 9))
        try usage.balance.save(start)
        try usage.balance.save(correction)
        
        let items = usage.run { usage.cardRows().items(for: [.balanceRecord(correction.id), .balanceRecord(start.id)]) }
        
        #expect(items.map { isStart($0) } == [false, true])
    }
    
    // MARK: - Inside a card
    
    @Test func aPlanCardTellsItsDaysApart() throws {
        let usage = try Usage()
        let plan = Fixture.plan()
        try usage.plans.save(plan)
        let receipt = try usage.receive(plan, planned: "2026-10-05", on: Fixture.day("2026-10-06"))
        let days: [TargetRef] = ["2026-08-05", "2026-09-05", "2026-10-05", "2026-11-05", "2026-12-05"].map { .expected(plan: plan.id, day: $0) }
        
        let items = usage.run { usage.cardRows().detailItems(for: days + [.income(receipt.id)], of: .plan(plan.id)) }
        
        #expect(items.map { status(of: $0) } == [nil, .missed, .received, .expected, .expected, .received])
        #expect(items.map { isOverdue($0) } == [false, false, false, true, false, false])
        #expect(items.map(\.isDeleted) == [true, false, false, false, false, false])
        #expect(items.map(\.ref) == days + [.income(receipt.id)])
    }
    
    @Test func aPaymentCardNumbersItsChargesAndDropsADayThatIsGone() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let days = ["2026-12-05", "2026-11-05", "2026-10-05", "2026-10-15"]
        
        usage.run {
            let numbers = [3, 2, 1].map { String(format: L10n("PaymentDetail.paymentNumber"), $0) }
            let items = usage.cardRows().detailItems(for: days.map { .charge(payment: netflix.id, day: $0) }, of: .payment(netflix.id))
            
            #expect(items.map { number(of: $0) } == numbers + [nil])
            #expect(items.map(\.isDeleted) == [false, false, false, true])
        }
    }
    
    // MARK: - Helpers
    
    private func charge(of item: CardRowItem) -> (item: PaymentItem, subtitle: String?)? {
        guard case .payment(let payment, let subtitle) = item.content else { return nil }
        return (payment, subtitle)
    }
    
    private func subtitle(of item: CardRowItem) -> String? {
        switch item.content {
        case .spend(let item): item.subtitle
        case .goalMove(let item): item.subtitle
        case .debt(let item): item.subtitle
        case .repayment(let item, _): item.subtitle
        case .ledgerEntry(let item): item.subtitle
        default: nil
        }
    }
    
    private func isStart(_ item: CardRowItem) -> Bool? {
        guard case .balance(let row) = item.content else { return nil }
        return row.isStart
    }
    
    private func status(of item: CardRowItem) -> IncomeStatus? {
        guard case .receipt(let status, _, _, _, _) = item.content else { return nil }
        return status
    }
    
    private func isOverdue(_ item: CardRowItem) -> Bool {
        guard case .receipt(_, _, _, _, let isOverdue) = item.content else { return false }
        return isOverdue
    }
    
    private func number(of item: CardRowItem) -> String? {
        guard case .charge(_, let number, _) = item.content else { return nil }
        return number
    }
}
