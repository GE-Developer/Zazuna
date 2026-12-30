//
//  CardRowFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardRowFactory {
    private typealias Row = (name: String, content: CardRowContent)
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var days: SpendDateFormatter {
        Formatters.current.dates
    }
    
    let calendar: Calendar
    let now: Date
    
    private let incomes = SpendStore.incomes
    private let payments = PaymentStore.shared
    private let plans = IncomePlanStore.shared
    private let goals = GoalStore.shared
    private let debts = DebtStore.shared
    private let assets = AssetStore.shared
    private let balance = BalanceStore.shared
    private let currency = CurrencyManager.shared
    private let reader = RecordReader()
    private let spendItems = SpendItemFactory()
    private let paymentItems = PaymentItemFactory()
    private let incomeItems = IncomeItemFactory()
    private let goalItems = GoalItemFactory()
    private let debtItems = DebtItemFactory()
    private let assetItems = AssetItemFactory()
    private let ledgerItems = LedgerItemFactory()
    private let balanceItems = BalanceItemFactory()
    
    init(calendar: Calendar, now: Date) {
        self.calendar = calendar
        self.now = now
    }
    
    func item(for ref: TargetRef, id: Int = 0, namesParent: Bool = true) -> CardRowItem {
        let ref = received(ref)
        guard let row = row(of: ref, namesParent: namesParent) ?? lockedRow(of: ref) else { return deleted(ref, id: id) }
        return CardRowItem(id: id, ref: ref, name: row.name, content: row.content)
    }
    
    func items(for refs: [TargetRef], namesParent: Bool = true) -> [CardRowItem] {
        refs.enumerated().map { item(for: $0.element, id: $0.offset, namesParent: namesParent) }
    }
    
    func detailItems(for refs: [TargetRef], of target: TargetRef) -> [CardRowItem] {
        switch target {
        case .payment(let id): chargeItems(for: refs, paymentID: id)
        case .plan(let id): receiptItems(for: refs, planID: id)
        default: items(for: refs, namesParent: false)
        }
    }
    
    private func received(_ ref: TargetRef) -> TargetRef {
        guard case .expected(let planID, let day) = ref, let receipt = incomes.spend(id: .receipt(plan: planID, day: day)) else { return ref }
        return .income(receipt.id)
    }
    
    private func deleted(_ ref: TargetRef, id: Int) -> CardRowItem {
        CardRowItem(id: id, ref: ref, name: "", content: .deleted(title: L10n("Assistant.deleted")))
    }
    
    // MARK: - Rows
    
    private func row(of ref: TargetRef, namesParent: Bool) -> Row? {
        switch ref {
        case .charge(let id, let day): payments.payment(id: id).flatMap { charge(of: $0, day: day) }
        case .expected(let id, let day): expected(planID: id, day: day)
        default: reader.value(of: ref).flatMap { row(of: $0, namesParent: namesParent) }
        }
    }
    
    private func row(of value: RecordValue, namesParent: Bool) -> Row? {
        switch value {
        case .spend(let spend): row(of: spend)
        case .payment(let payment): (payment.name, .payment(paymentItems.item(for: payment, today: now), subtitle: nil))
        case .plan(let plan): (plan.name, .plan(incomeItems.item(for: plan, received: incomes.spends(ofPlan: plan.id), today: now)))
        case .goal(let goal): (goal.name, .goal(goalItems.item(for: goal, today: now)))
        case .goalMove(let move): row(of: move, namesGoal: namesParent)
        case .debt(let debt): (debt.name, .debt(debtItems.item(for: debt, today: now, namesSide: namesParent)))
        case .repayment(let repayment): row(of: repayment, namesDebt: namesParent)
        case .asset(let asset): (asset.name, .asset(assetItems.item(for: asset, today: now)))
        case .ledgerEntry(let entry): row(of: entry, namesAsset: namesParent)
        case .balanceRecord(let record): row(of: record)
        case .category(let category): (category.title, .category(category, title: category.title, kind: category.kind.pluralTitle))
        case .paidMark: nil
        }
    }
    
    private func lockedRow(of ref: TargetRef) -> Row? {
        guard let record = reader.lockedRecord(of: ref), let kind = lockedKind(of: record), let row = row(of: record, namesParent: false) else { return nil }
        return (kind.rowTitle, .locked(row.content, kind: kind))
    }
    
    private func lockedKind(of record: RecordValue) -> LockedKind? {
        switch record {
        case .payment: .payments
        case .goal: .goals
        case .debt: .debts
        case .asset: .assets
        case .spend, .plan, .goalMove, .repayment, .ledgerEntry, .balanceRecord, .category, .paidMark: nil
        }
    }
    
    private func row(of spend: Spend) -> Row {
        let day = days.dayTitle(spend.day, today: now)
        var item = spendItems.item(for: spend)
        item.subtitle = day
        item.accessibilityLabel += ", " + day
        return (item.title, .spend(item))
    }
    
    private func charge(of payment: Payment, day: String) -> Row? {
        guard let date = calendar.date(fromDay: day) else { return nil }
        
        let item = PaymentItem(
            payment: payment,
            amount: money.strings(payment.price(on: date, calendar: calendar), code: payment.currencyCode),
            dueDate: date,
            duePeriod: DuePeriod(from: now, to: date)
        )
        let isPaid = payment.paidAmount(on: date, calendar: calendar) != nil
        let paidText = String(format: L10n("PaidAmount.paid"), Formatters.current.incomeDates.dayText(date, today: now))
        return (payment.name, .payment(item, subtitle: isPaid ? paidText : days.dayTitle(date, today: now)))
    }
    
    private func expected(planID: UUID, day: String) -> Row? {
        guard let plan = plans.plan(id: planID), let date = calendar.date(fromDay: day) else { return nil }
        return (plan.name, .expected(incomeItems.item(for: ExpectedIncome(plan: plan, date: date), today: now)))
    }
    
    private func row(of move: GoalMove, namesGoal: Bool) -> Row? {
        guard let goal = goals.goal(id: move.goalID) else { return nil }
        
        let income = move.incomeID.flatMap { incomes.spend(id: $0) }
        let subtitle = dated(move.day, parent: namesGoal ? goal.name : nil)
        var item = goalItems.moveItem(for: move, goal: goal, incomes: income.map { [$0.id: $0] } ?? [:])
        item.subtitle = subtitle
        item.accessibilityLabel += ", " + subtitle
        return (item.title, .goalMove(item))
    }
    
    private func row(of repayment: DebtPayment, namesDebt: Bool) -> Row? {
        guard let debt = debts.debt(id: repayment.debtID) else { return nil }
        
        let details = [namesDebt ? debt.kind.title : nil, dated(repayment.day, parent: namesDebt ? debt.name : nil)].compactMap(\.self)
        var item = debtItems.paymentItem(for: repayment)
        item.subtitle = details.joined(separator: "\n")
        item.accessibilityLabel += ", " + details.joined(separator: ", ")
        return (item.title, .repayment(item, color: debts.color(of: debt)))
    }
    
    private func row(of entry: AssetEntry, namesAsset: Bool) -> Row? {
        guard let asset = assets.asset(id: entry.assetID) else { return nil }
        
        let subtitle = dated(entry.day, parent: namesAsset ? asset.name : nil)
        var item = ledgerItems.item(for: entry, asset: asset)
        item.subtitle = subtitle
        item.accessibilityLabel += ", " + subtitle
        return (item.title, .ledgerEntry(item))
    }
    
    private func row(of record: BalanceRecord) -> Row {
        let step = BalanceStep(record: record, isStart: balance.isStart(record), difference: nil, excludedCount: 0)
        let item = balanceItems.row(of: step, baseCode: currency.baseCode, today: now)
        return (item.title, .balance(item))
    }
    
    private func dated(_ day: Date, parent: String?) -> String {
        let title = days.dayTitle(day, today: now)
        return parent.map { String(format: L10n("Income.when"), $0, title) } ?? title
    }
    
    // MARK: - History
    
    private func chargeItems(for refs: [TargetRef], paymentID: UUID) -> [CardRowItem] {
        guard let payment = payments.payment(id: paymentID) else { return items(for: refs) }
        
        let history = PaymentHistoryCalculator(calendar: calendar).history(of: payment, today: now)
        return refs.enumerated().map { index, ref in
            guard case .charge(_, let day) = ref, let entry = history.entries.first(where: { calendar.dayString(from: $0.date) == day }) else {
                return deleted(ref, id: index)
            }
            return CardRowItem(id: index, ref: ref, name: payment.name, content: .charge(
                date: Formatters.current.day.string(entry.date),
                number: String(format: L10n("PaymentDetail.paymentNumber"), entry.number),
                amount: money.strings(entry.amount, code: payment.currencyCode)
            ))
        }
    }
    
    private func receiptItems(for refs: [TargetRef], planID: UUID) -> [CardRowItem] {
        guard let plan = plans.plan(id: planID) else { return items(for: refs) }
        
        let history = IncomeScheduleCalculator(calendar: calendar).history(of: plan, received: incomes.spends(ofPlan: planID), today: now)
        return refs.enumerated().map { index, ref in
            guard let entry = history.first(where: { isEntry($0, at: ref) }) else {
                return deleted(ref, id: index)
            }
            return CardRowItem(id: index, ref: ref, name: plan.name, content: .receipt(
                entry.status,
                date: Formatters.current.day.string(entry.date),
                title: incomeItems.status(entry.status),
                amount: incomeItems.amount(of: entry),
                isOverdue: entry.status == .expected && entry.date < calendar.startOfDay(for: now)
            ))
        }
    }
    
    private func isEntry(_ entry: IncomeHistoryEntry, at ref: TargetRef) -> Bool {
        switch ref {
        case .income(let id): entry.spend?.id == id
        case .expected(let planID, let day): entry.spend == nil ? calendar.dayString(from: entry.date) == day : entry.spend?.id == .receipt(plan: planID, day: day)
        default: false
        }
    }
}
