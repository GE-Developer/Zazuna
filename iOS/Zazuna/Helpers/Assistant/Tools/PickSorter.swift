//
//  PickSorter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum PickSorter {
    private typealias Charge = (ref: TargetRef, day: String, amount: Decimal?)
    
    static func first(_ pick: PickKind, of refs: [TargetRef], type: TargetType, snapshot: AssistantSnapshot) -> TargetRef? {
        let byAmount = pick == .largest || pick == .smallest
        guard type != .balance || !byAmount else { return nil }
        guard pick != .none, refs.count > 1 else { return refs.first }
        
        let isHighest = pick == .largest || pick == .newest
        let convert = snapshot.currency.conversion
        
        switch type {
        case .spend, .income:
            let spends = items(refs, from: type == .income ? snapshot.incomes : snapshot.spends) { $0.id }
            let calculator = SpendCalculator()
            let picked = byAmount
                ? ranked(spends, descending: isHighest) { calculator.baseAmount(of: $0, baseCode: snapshot.currency.baseCode, convert: convert) }
                : dated(spends, newest: isHighest) { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
            return picked.map { type == .income ? .income($0.id) : .spend($0.id) }
        case .subscription, .bill:
            guard case .payment? = refs.first else {
                let charges = refs.compactMap { charge(of: $0, snapshot: snapshot, convert: convert) }
                let picked = byAmount ? ranked(charges, descending: isHighest) { $0.amount } : dated(charges, newest: isHighest) { $0.day < $1.day }
                return picked?.ref
            }
            let payments = items(refs, from: snapshot.payments) { $0.id }
            return paymentPick(pick, among: firstSection(sections(of: payments, snapshot: snapshot)), convert: convert, snapshot: snapshot).map { .payment($0.id) }
        case .regularIncome:
            guard case .plan? = refs.first else { return first(pick, of: refs, type: .income, snapshot: snapshot) }
            let plans = items(refs, from: snapshot.plans) { $0.id }
            let shown = firstSection([plans.filter { !$0.isArchived }, plans.filter(\.isArchived)])
            let picked = byAmount
                ? ranked(shown, descending: isHighest) { plan in plan.amount.flatMap { convert($0, plan.currencyCode) } }
                : dated(shown, newest: isHighest) { ($0.firstDate, $0.createdAt) < ($1.firstDate, $1.createdAt) }
            return picked.map { .plan($0.id) }
        case .goal:
            let goals = items(refs, from: snapshot.goals) { $0.id }
            let shown = firstSection([goals.filter { !$0.isCompleted }, goals.filter(\.isCompleted)])
            let picked = byAmount
                ? ranked(shown, descending: isHighest) { goal in goal.target.flatMap { convert($0, goal.currencyCode) } }
                : dated(shown, newest: isHighest) { $0.createdAt < $1.createdAt }
            return picked.map { .goal($0.id) }
        case .debt:
            let calculator = DebtCalculator(calendar: snapshot.calendar)
            let repaid: (Debt) -> Decimal = { debt in calculator.repaid(by: snapshot.debtPayments[debt.id] ?? []) }
            let debts = items(refs, from: snapshot.debts) { $0.id }
            let shown = firstSection([debts.filter { !calculator.isRepaid($0, repaid: repaid($0)) }, debts.filter { calculator.isRepaid($0, repaid: repaid($0)) }])
            let picked = byAmount
                ? ranked(shown, descending: isHighest) { convert(calculator.left(of: $0, repaid: repaid($0)), $0.currencyCode) }
                : dated(shown, newest: isHighest) { $0.createdAt < $1.createdAt }
            return picked.map { .debt($0.id) }
        case .asset:
            let assets = items(refs, from: snapshot.assets) { $0.id }
            let picked = byAmount
                ? ranked(AssetCalculator().sorted(assets, convert: convert), descending: isHighest) { asset in asset.amount.flatMap { convert($0, asset.currencyCode) } }
                : dated(assets, newest: isHighest) { $0.createdAt < $1.createdAt }
            return picked.map { .asset($0.id) }
        case .goalMove:
            let moves = items(refs, from: snapshot.moves) { $0.id }
            let picked = byAmount
                ? ranked(moves, descending: isHighest) { baseAmount(of: $0, snapshot: snapshot) }
                : dated(moves, newest: isHighest) { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
            return picked.map { .goalMove($0.id) }
        case .repayment:
            let repayments = items(refs, from: snapshot.debtPayments.values.flatMap { $0 }) { $0.id }
            let picked = byAmount
                ? ranked(repayments, descending: isHighest) { convert($0.amount, $0.currencyCode) }
                : dated(repayments, newest: isHighest) { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
            return picked.map { .repayment($0.id) }
        case .ledgerEntry:
            let entries = items(refs, from: snapshot.entries.values.flatMap { $0 }) { $0.id }
            let picked = byAmount
                ? ranked(entries, descending: isHighest) { baseAmount(of: $0, snapshot: snapshot) }
                : dated(entries, newest: isHighest) { ($0.day, $0.createdAt) < ($1.day, $1.createdAt) }
            return picked.map { .ledgerEntry($0.id) }
        case .balance:
            let records = items(refs, from: snapshot.balanceRecords) { $0.id }
            return dated(records, newest: isHighest) { BalanceRecord.isOrdered($0, $1) }.map { .balanceRecord($0.id) }
        case .category, .imports, .settings:
            return refs.first
        }
    }
    
    static func sections(of payments: [Payment], snapshot: AssistantSnapshot) -> [[Payment]] {
        let recurrence = RecurrenceCalculator(calendar: snapshot.calendar)
        let isEnded: (Payment) -> Bool = { payment in
            recurrence.nextDueDate(for: payment, from: payment.settledEnd(today: snapshot.today, calendar: snapshot.calendar)) == nil
        }
        let active = payments.filter { !$0.isArchived }
        return [active.filter { !isEnded($0) }, active.filter { isEnded($0) }, payments.filter(\.isArchived)]
    }
    
    private static func paymentPick(_ pick: PickKind, among payments: [Payment], convert: TotalsCalculator.Conversion, snapshot: AssistantSnapshot) -> Payment? {
        let sort: PaymentSort = switch pick {
        case .largest: .highestCost
        case .smallest: .lowestCost
        case .none, .newest, .oldest: .startDate
        }
        let sorted = PaymentSorter(calendar: snapshot.calendar).sorted(payments, by: sort, today: snapshot.today, convert: convert) { _ in nil }
        
        guard pick == .newest, let latest = sorted.last?.firstBillDate else { return sorted.first }
        return sorted.first { $0.firstBillDate == latest }
    }
    
    private static func charge(of ref: TargetRef, snapshot: AssistantSnapshot, convert: TotalsCalculator.Conversion) -> Charge? {
        guard case .charge(let id, let day) = ref else { return nil }
        
        let payment = snapshot.payments.first { $0.id == id }
        return (ref, day, payment.flatMap { payment in payment.paidAmounts[day].flatMap { convert($0, payment.currencyCode) } })
    }
    
    private static func baseAmount(of item: some Convertible, snapshot: AssistantSnapshot) -> Decimal? {
        ConversionCalculator().amount(of: item, in: snapshot.currency.baseCode, exchange: snapshot.currency.exchange)
    }
    
    private static func firstSection<Item>(_ sections: [[Item]]) -> [Item] {
        sections.first { !$0.isEmpty } ?? []
    }
    
    private static func items<Item>(_ refs: [TargetRef], from list: [Item], id: (Item) -> UUID) -> [Item] {
        let byID = Dictionary(list.map { (id($0), $0) }) { first, _ in first }
        return refs.compactMap { ref in AssistantSelector.itemID(of: ref).flatMap { byID[$0] } }
    }
    
    private static func ranked<Item>(_ items: [Item], descending: Bool, by key: (Item) -> Decimal?) -> Item? {
        items.min { first, second in
            switch (key(first), key(second)) {
            case let (firstKey?, secondKey?): descending ? firstKey > secondKey : firstKey < secondKey
            case (.some, .none): true
            default: false
            }
        }
    }
    
    private static func dated<Item>(_ items: [Item], newest: Bool, isEarlier: (Item, Item) -> Bool) -> Item? {
        newest ? items.max { isEarlier($0, $1) } : items.min { isEarlier($0, $1) }
    }
}
