//
//  OverviewBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct OverviewBuilder: Sendable {
    private struct Side {
        let name: String
        let past: String
        let now: Decimal
        let last: Decimal
        let byDay: Decimal
        let month: Decimal
    }
    
    private var calendar: Calendar {
        snapshot.calendar
    }
    
    private var today: Date {
        snapshot.today
    }
    
    private var code: String {
        snapshot.currency.baseCode
    }
    
    let snapshot: AssistantSnapshot
    
    static let lengthLimit = 4_500
    
    private let rowLimit = 3
    
    func block() -> AssistantResultsBlock {
        let blocks = (0...rowLimit).reversed().lazy.map { AssistantResults.overview(section(rows: $0), locale: snapshot.locale) }
        return blocks.first { $0.text.utf16.count <= Self.lengthLimit } ?? AssistantResults.overview(section(rows: 0), locale: snapshot.locale)
    }
    
    func section(rows limit: Int) -> ResultSection {
        var section = ResultSection(opLine: "", rows: [], facts: [ResultFact(label: "today", value: .day(calendar.dayString(from: today)))])
        
        addBalance(to: &section)
        let hasCategories = addMonths(rows: limit, to: &section)
        let hasCharges = addPayments(rows: limit, to: &section)
        addNextIncome(to: &section)
        addGoals(rows: limit, to: &section)
        addDebts(rows: limit, to: &section)
        addAssets(rows: limit, to: &section)
        
        let orders = [
            hasCategories ? "categories by total this month, high to low" : nil,
            hasCharges ? "next charges soonest first" : nil
        ].compactMap(\.self)
        section.opLine = orders.isEmpty ? "totals only" : orders.joined(separator: "; ")
        return section
    }
    
    // MARK: - Balance
    
    private func addBalance(to section: inout ResultSection) {
        guard let amount = snapshot.baseBalance else {
            section.facts.append(ResultFact(label: "balance", value: .text(ShowOutlook.balanceState(in: snapshot))))
            return
        }
        
        section.facts.append(money(amount, "balance now"))
        addCount(snapshot.balance?.summary?.excludedCount ?? 0, "records without a rate, left out of the balance", to: &section)
    }
    
    // MARK: - Months
    
    private func addMonths(rows limit: Int, to section: inout ResultSection) -> Bool {
        let history = ReviewBuilder(snapshot: snapshot).months()
        guard !history.isEmpty else { return false }
        
        let month = calendar.monthStart(of: today)
        let found = found(from: month, to: today)
        let spent = found.main.total(income: false)
        let earned = found.main.total(income: true)
        let last = calendar.date(byAdding: .month, value: -1, to: month).flatMap { start in history.first { $0.start == start } }
        let usual = UsualSpending(before: month, history: history.map { (start: $0.start, outgoing: $0.outgoing.amount) }, calendar: calendar)
        let usualDays = usual.map { periods(byDayOf: $0, month: month) } ?? []
        let usualMonths = history.filter { usual?.months.contains($0.start) == true }
        let missing = found.main.records.filter { $0.base == nil }
        let spending = Side(
            name: "spending",
            past: "spent",
            now: spent,
            last: last?.outgoing.amount ?? 0,
            byDay: usualDays.map { $0.total(income: false) }.average,
            month: usual?.amount ?? 0
        )
        let income = Side(
            name: "income",
            past: "income",
            now: earned,
            last: last?.income.amount ?? 0,
            byDay: usualDays.map { $0.total(income: true) }.average,
            month: usualMonths.map(\.income.amount).average
        )
        
        section.facts.append(money(spent, "spent this month so far"))
        addCount(missing.filter { $0.kind != .income }.count, "records without a rate, left out of the spending this month", to: &section)
        addUsual(spending, usual: usual, last: last?.start, to: &section)
        
        if max(income.now, income.last, income.month) > 0 {
            section.facts.append(money(earned, "income this month so far"))
            addCount(missing.filter { $0.kind == .income }.count, "records without a rate, left out of the income this month", to: &section)
            addUsual(income, usual: usual, last: last?.start, to: &section)
        }
        if spending.last > 0, income.last > 0, spending.last != income.last {
            let label = income.last > spending.last ? "last month income above spending by" : "last month spending above income by"
            section.facts.append(money(abs(income.last - spending.last), label))
        }
        let moves = snapshot.moves.filter { $0.day >= month }
        let putAside = GoalCalculator(calendar: calendar).balance(of: moves, code: code, exchange: snapshot.currency.exchange).deposited
        if putAside > 0 {
            section.facts.append(money(putAside, "put aside in goals this month"))
        }
        
        let hasCategories = addCategories(found.groups, spent: spent, limit: limit, to: &section)
        addBiggest(among: found.main.records, to: &section)
        return hasCategories
    }
    
    private func addUsual(_ side: Side, usual: UsualSpending?, last: Date?, to section: inout ResultSection) {
        let names = usual.map { AssistantResults.names(ofMonths: $0.months, calendar: calendar) } ?? ""
        let isSingle = usual?.onlyMonth != nil
        let difference = rounded(side.now - side.byDay)
        
        if usual != nil, difference == 0 {
            section.facts.append(money(side.byDay, isSingle ? "\(side.name) by this day of the month in \(names)" : "usual \(side.name) by this day of the month, average of \(names)"))
        } else if usual != nil {
            section.facts.append(money(abs(difference), "\(side.name) this month \(difference > 0 ? "above" : "below") \(isSingle ? names : "the usual") by this day by"))
        }
        if side.last > 0 {
            section.facts.append(money(side.last, "\(side.past) last month"))
        }
        if let usual, usual.onlyMonth == nil || usual.onlyMonth != last {
            section.facts.append(money(side.month, "\(isSingle ? "\(side.name) of the full month of \(names)" : "usual \(side.name) of a full month"), not comparable with this month so far"))
        }
    }
    
    private func addCategories(_ groups: [SearchGroup], spent: Decimal, limit: Int, to section: inout ResultSection) -> Bool {
        guard spent > 0 else { return false }
        
        let shown = groups.filter { $0.total > 0 }.prefix(limit)
        for group in shown {
            let category = group.categoryID.flatMap { id in snapshot.categories.first { $0.id == id } }
            let row = category.flatMap { category in
                AssistantResults.add(ResultRow(name: snapshot.categoryNames[category.id] ?? "", codes: ["category", KindCode(category.kind).word]), to: &section)
            }
            let label = row == nil ? "without a category, " : ""
            section.facts.append(money(group.total, label + "total this month", row: row))
            section.facts.append(ResultFact(row: row, label: label + "share of spending this month", value: .percent(group.total.percent(of: spent))))
        }
        return !shown.isEmpty
    }
    
    private func addBiggest(among records: [SearchRecord], to section: inout ResultSection) {
        let expenses = records.filter { $0.kind == .spending }
        guard let biggest = expenses.max(by: { ($0.base ?? 0) < ($1.base ?? 0) }), let amount = biggest.base else { return }
        
        let category = biggest.categoryID.flatMap { snapshot.categoryNames[$0] }
        let row = AssistantResults.add(AssistantResults.row(ofRecord: biggest.name, what: "one-time expense", category: category), to: &section)
        section.facts.append(money(amount, "biggest one-time expense this month", row: row))
        section.facts.append(ResultFact(row: row, label: "day", value: .day(calendar.dayString(from: biggest.day))))
    }
    
    // MARK: - Payments
    
    private func addPayments(rows limit: Int, to section: inout ResultSection) -> Bool {
        let active = snapshot.payments.filter { AssistantContext.state(of: $0, today: today, calendar: calendar) == "active" }
        guard !active.isEmpty else { return false }
        
        let kinds = [(kind: PaymentKind.subscription, name: "active subscriptions"), (kind: .expense, name: "active bills")]
        let groups = kinds.map { kind in (name: kind.name, payments: active.filter { $0.kind == kind.kind }) }.filter { !$0.payments.isEmpty }
        section.facts += groups.map { money(summary(of: $0.payments, mode: .timeAdjusted).amount, "average cost a month in total, \($0.name)") }
        section.facts += groups.map { ResultFact(label: $0.name, value: .count($0.payments.count)) }
        section.facts.append(money(summary(of: active, mode: .stillToPay).amount, "left to pay this month in total, subscriptions and bills"))
        addCount(summary(of: active, mode: .timeAdjusted).excludedCount, "subscriptions and bills without a rate, left out of their totals", to: &section)
        
        let next = charges(of: active).prefix(limit)
        for charge in next {
            let row = AssistantResults.add(ResultRow(name: charge.payment.name, codes: [KindCode(charge.payment.kind).rawValue]), to: &section, merges: false)
            section.facts += charge.payment.amount.map { price(of: $0, code: charge.payment.currencyCode, label: "next charge", row: row) } ?? []
            section.facts.append(ResultFact(row: row, label: "next charge on", value: .day(calendar.dayString(from: charge.day))))
        }
        return !next.isEmpty
    }
    
    private func charges(of payments: [Payment]) -> [(payment: Payment, day: Date)] {
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let charges = payments.compactMap { payment -> (payment: Payment, day: Date)? in
            let start = payment.settledEnd(today: today, calendar: calendar)
            return recurrence.nextDueDate(for: payment, from: start).map { (payment: payment, day: $0) }
        }
        return charges.sorted { ($0.day, $0.payment.name) < ($1.day, $1.payment.name) }
    }
    
    private func summary(of payments: [Payment], mode: CostMode) -> CostSummary {
        TotalsCalculator(calendar: calendar).summary(of: payments, mode: mode, period: .month, today: today, convert: snapshot.currency.conversion)
    }
    
    // MARK: - Income
    
    private func addNextIncome(to section: inout ResultSection) {
        let schedule = IncomeScheduleCalculator(calendar: calendar)
        let next = snapshot.plans
            .compactMap { plan in schedule.nextDate(of: plan, received: snapshot.incomes, today: today).map { (plan: plan, day: $0) } }
            .min { $0.day < $1.day }
        guard let next else { return }
        
        let row = AssistantResults.add(ResultRow(name: next.plan.name, codes: ["regular income"]), to: &section)
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: next.day).day ?? 0
        section.facts += next.plan.amount.map { price(of: $0, code: next.plan.currencyCode, label: "next income", row: row) } ?? []
        section.facts.append(ResultFact(row: row, label: "next income on", value: .day(calendar.dayString(from: next.day))))
        section.facts.append(ResultFact(row: row, label: "days until the next income", value: .count(days)))
    }
    
    // MARK: - Goals
    
    private func addGoals(rows limit: Int, to section: inout ResultSection) {
        let calculator = GoalCalculator(calendar: calendar)
        let goals = snapshot.savedGoals.filter { !$0.goal.isCompleted }.map { goal, saved in
            (goal: goal, saved: saved, status: calculator.status(of: goal, saved: saved, today: today))
        }
        guard !goals.isEmpty else { return }
        
        let totals = GoalTotals()
        let convert = snapshot.currency.conversion
        let summary = totals.saved(goals.map { (goal: $0.goal, saved: $0.saved) }, convert: convert)
        let needs = goals.map { item in
            (goal: item.goal, need: item.status == .saving ? calculator.monthlyNeed(of: item.goal, saved: item.saved, today: today) : nil)
        }
        section.facts.append(money(summary.amount, "saved in goals in total"))
        section.facts += [
            totals.targets(of: goals.map(\.goal), convert: convert).map { money($0, "targets of goals in total") },
            totals.needPerMonth(needs, convert: convert).map { money($0, "need a month in total, goals") }
        ].compactMap(\.self)
        addCount(goals.filter { $0.status == .overdue }.count, "overdue goals", to: &section)
        addCount(summary.excludedCount, "goals without a rate, left out of their totals", to: &section)
        
        for item in goals.prefix(limit) {
            let row = AssistantResults.add(ResultRow(name: item.goal.name, codes: ["goal", AssistantContext.code(of: item.status)]), to: &section, merges: false)
            section.facts += price(of: item.saved, code: item.goal.currencyCode, label: "saved so far", row: row)
            section.facts += item.goal.target.map { price(of: max($0 - item.saved, 0), code: item.goal.currencyCode, label: "left", row: row) } ?? []
        }
    }
    
    // MARK: - Debts
    
    private func addDebts(rows limit: Int, to section: inout ResultSection) {
        let calculator = DebtCalculator(calendar: calendar)
        let totals = DebtTotals()
        let convert = snapshot.currency.conversion
        let open = snapshot.debtsLeft.filter { $0.left > 0 }
        
        for kind in DebtKind.allCases {
            let debts = open.filter { $0.debt.kind == kind }
            guard !debts.isEmpty else { continue }
            
            let isMine = kind == .borrowed
            let summary = totals.left(debts, convert: convert)
            let repaid = { (item: (debt: Debt, left: Decimal)) in item.debt.amount - item.left }
            let needs = debts.map { (debt: $0.debt, need: calculator.monthlyNeed(of: $0.debt, repaid: repaid($0), today: today)) }
            let overdueCount = debts.filter { calculator.isOverdue($0.debt, repaid: repaid($0), today: today) }.count
            
            section.facts.append(money(summary.amount, isMine ? "owed by the user in total" : "owed to the user in total"))
            section.facts += [totals.needPerMonth(needs, convert: convert).map { money($0, "need a month in total, debts the user owes") }].compactMap(\.self)
            addCount(overdueCount, isMine ? "overdue debts the user owes" : "overdue debts owed to the user", to: &section)
            addCount(summary.excludedCount, "debts without a rate, left out of the total \(isMine ? "the user owes" : "owed to the user")", to: &section)
            
            for item in debts.prefix(isMine ? limit : 0) {
                let row = AssistantResults.add(ResultRow(name: item.debt.name, codes: ["debt", kind.rawValue]), to: &section, merges: false)
                section.facts += ShowTool.facts(of: [CardFigure(key: .left, value: AssistantResults.money(item.left, code: item.debt.currencyCode))], row: row, side: kind, currency: snapshot.currency)
            }
        }
    }
    
    // MARK: - Assets
    
    private func addAssets(rows limit: Int, to section: inout ResultSection) {
        let calculator = AssetCalculator()
        let convert = snapshot.currency.conversion
        let values = calculator.values(of: snapshot.assets, convert: convert)
        let summary = calculator.summary(of: snapshot.assets, convert: convert)
        
        if !snapshot.assets.isEmpty {
            section.facts.append(money(summary.amount, "value of assets in total"))
            addCount(snapshot.assets.filter { $0.amount == nil }.count, "assets without a value, not in the total", to: &section)
            addCount(summary.excludedCount, "assets without a rate, not in the total", to: &section)
        }
        
        let worth = snapshot.worth
        if [worth.assets.amount > 0, worth.balance != nil, worth.borrowed.amount > 0].filter(\.self).count > 1 {
            section.facts += WorthFacts.facts(of: worth, code: code)
        }
        
        for item in values.prefix(limit) where summary.amount > 0 {
            let row = AssistantResults.add(ResultRow(name: item.asset.name, codes: ["asset"]), to: &section, merges: false)
            section.facts.append(money(item.amount, "value", row: row))
            section.facts.append(ResultFact(row: row, label: "share of assets", value: .percent(item.amount.percent(of: summary.amount))))
        }
    }
    
    // MARK: - Search
    
    private func found(from start: Date, to stop: Date) -> SearchResult {
        let query = SearchQuery(from: calendar.dayString(from: start), to: calendar.dayString(from: stop), group: .category)
        return SearchEngine(calendar: calendar, today: today).run(query, data: SearchData(snapshot))
    }
    
    private func periods(byDayOf usual: UsualSpending, month: Date) -> [SearchPeriod] {
        UsualSpending.spans(from: month, to: today, calendar: calendar)
            .filter { usual.months.contains($0.from) }
            .map { found(from: $0.from, to: $0.to).main }
    }
    
    // MARK: - Facts
    
    private func money(_ amount: Decimal, _ label: String, row: Int? = nil) -> ResultFact {
        ResultFact(row: row, label: label, value: AssistantResults.money(rounded(amount), code: code))
    }
    
    private func rounded(_ amount: Decimal) -> Decimal {
        amount.rounded(fractionDigits: CurrencyDigits.fractionDigits(of: code))
    }
    
    private func price(of amount: Decimal, code: String, label: String, row: Int?) -> [ResultFact] {
        AssistantResults.money(amount, code: code, label: label, row: row, currency: snapshot.currency)
    }
    
    private func addCount(_ count: Int, _ label: String, to section: inout ResultSection) {
        guard count > 0 else { return }
        section.facts.append(ResultFact(label: label, value: .count(count)))
    }
}
