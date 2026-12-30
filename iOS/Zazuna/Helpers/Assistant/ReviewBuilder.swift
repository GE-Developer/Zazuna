//
//  ReviewBuilder.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReviewBuilder: Sendable {
    private var code: String {
        snapshot.currency.baseCode
    }
    
    private var signals: SignalFinder {
        SignalFinder(snapshot: snapshot)
    }
    
    let snapshot: AssistantSnapshot
    
    private let shownMonths = 6
    private let topCount = 3
    private let frequentVisits = 3
    private let maxRises = 3
    private let maxGoals = 3
    private let outflowKinds: [CategoryKind] = [.spending, .expense, .subscription]
    
    func months() -> [FlowMonth] {
        CashflowCalculator(calendar: snapshot.calendar).months(
            payments: snapshot.payments,
            spends: snapshot.spends,
            incomes: snapshot.incomes,
            moves: snapshot.moves,
            categories: snapshot.categories,
            today: snapshot.today,
            baseCode: code,
            convert: snapshot.currency.conversion
        )
    }
    
    func hasRecords(_ month: FlowMonth) -> Bool {
        !month.amounts.isEmpty || !month.excluded.isEmpty
    }
    
    func card(of month: Date, history: [FlowMonth]) -> ReviewCard {
        let calendar = snapshot.calendar
        let number = calendar.monthNumber(of: month)
        let shown = CashflowCalculator(calendar: calendar).months(in: MonthSpan(first: number - shownMonths + 1, last: number), of: history)
        
        return ReviewCard(
            month: calendar.monthString(from: month),
            day: calendar.dayString(from: snapshot.today),
            baseCode: code,
            months: shown.map { flow in
                ReviewMonth(
                    start: calendar.monthString(from: flow.start),
                    income: flow.income.amount,
                    outgoing: flow.outgoing.amount,
                    setAside: flow.setAside,
                    excludedCount: flow.excluded.count,
                    amounts: flow.amounts
                        .map { ReviewAmount(kind: $0.key.kind, categoryID: $0.key.categoryID, amount: $0.value) }
                        .sorted { ($0.kind.rawValue, $0.categoryID?.uuidString ?? "") < ($1.kind.rawValue, $1.categoryID?.uuidString ?? "") }
                )
            }
        )
    }
    
    func section(of month: Date, history: [FlowMonth]) -> ResultSection {
        let flow = history.first { $0.start == month } ?? FlowMonth(start: month)
        let usual = UsualSpending(before: month, history: history.map { (start: $0.start, outgoing: $0.outgoing.amount) }, calendar: snapshot.calendar)
        let usualFlows = history.filter { usual?.months.contains($0.start) == true }
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        figures(of: flow, month: month, usual: usual, usualFlows: usualFlows, section: &section)
        let top = top(of: flow, usual: usual, usualFlows: usualFlows, section: &section)
        let notable = notable(in: month, section: &section)
        
        section.opLine = [
            "review: spending is everything that went out, subscriptions and bills included",
            top.isEmpty ? nil : "top \(AssistantResults.handles(of: top)) by total, high to low",
            notable.isEmpty ? nil : "notable \(AssistantResults.handles(of: notable))"
        ].compactMap(\.self).joined(separator: "; ")
        return section
    }
    
    // MARK: - Figures
    
    private func figures(of flow: FlowMonth, month: Date, usual: UsualSpending?, usualFlows: [FlowMonth], section: inout ResultSection) {
        let spent = flow.outgoing.amount.rounded
        let earned = flow.income.amount.rounded
        let setAside = flow.setAside.rounded
        
        section.facts.append(ResultFact(label: "month", value: .month(snapshot.calendar.monthString(from: month))))
        section.facts.append(ResultFact(label: "spending", value: AssistantResults.money(spent, code: code)))
        if earned > 0 {
            section.facts.append(ResultFact(label: "income", value: AssistantResults.money(earned, code: code)))
        }
        if setAside > 0 {
            section.facts.append(ResultFact(label: "set aside for goals from the month's income", value: AssistantResults.money(setAside, code: code)))
        }
        section.facts.append(ResultFact(label: "records", value: .count(records(in: month).count)))
        if !flow.excluded.isEmpty {
            section.facts.append(ResultFact(label: "records without a rate", value: .count(flow.excluded.count)))
        }
        
        if spent > 0, earned > 0, spent != earned {
            section.facts.append(ResultFact(label: earned > spent ? "income above spending by" : "spending above income by", value: AssistantResults.money(abs(earned - spent), code: code)))
        }
        
        guard let usual else { return }
        let name = name(of: usual)
        let usualSpent = usual.amount.rounded
        let usualEarned = usualFlows.map(\.income.amount).average.rounded
        
        section.facts.append(ResultFact(label: label(of: "spending", in: usual), value: AssistantResults.money(usualSpent, code: code)))
        if usualSpent > 0, spent != usualSpent {
            section.facts.append(ResultFact(label: "spending \(spent > usualSpent ? "above" : "below") \(name) by", value: AssistantResults.money(abs(spent - usualSpent), code: code)))
            section.facts.append(ResultFact(label: "spending against \(name), times", value: .ratio((spent / usualSpent).rounded(fractionDigits: 2))))
        }
        if earned > 0, usualEarned > 0 {
            section.facts.append(ResultFact(label: label(of: "income", in: usual), value: AssistantResults.money(usualEarned, code: code)))
        }
    }
    
    private func top(of flow: FlowMonth, usual: UsualSpending?, usualFlows: [FlowMonth], section: inout ResultSection) -> [Int] {
        let spent = flow.outgoing.amount
        let keys = flow.amounts.keys
            .filter { outflowKinds.contains($0.kind) }
            .sorted { first, second in
                let amounts = (flow.amounts[first] ?? 0, flow.amounts[second] ?? 0)
                guard amounts.0 == amounts.1 else { return amounts.0 > amounts.1 }
                
                let titles = (title(of: first), title(of: second))
                guard titles.0 == titles.1 else { return titles.0.localizedStandardCompare(titles.1) == .orderedAscending }
                return (first.kind.rawValue, first.categoryID?.uuidString ?? "") < (second.kind.rawValue, second.categoryID?.uuidString ?? "")
            }
            .prefix(topCount)
        
        return keys.compactMap { key in
            let amount = (flow.amounts[key] ?? 0).rounded
            let word = KindCode(key.kind).word
            let row = title(of: key).isEmpty ? nil : AssistantResults.add(ResultRow(name: title(of: key), codes: ["category", word]), to: &section)
            let label = row == nil ? "\(word) without a category, " : ""
            
            section.facts.append(ResultFact(row: row, label: label + "total", value: AssistantResults.money(amount, code: code)))
            if spent > 0 {
                section.facts.append(ResultFact(row: row, label: label + "share of spending", value: .percent((flow.amounts[key] ?? 0).percent(of: spent))))
            }
            
            let usualAmount = usualFlows.map { $0.amounts[key] ?? 0 }.average.rounded
            if let usual, usualAmount > 0, amount != usualAmount {
                section.facts.append(ResultFact(row: row, label: "\(label)\(amount > usualAmount ? "above" : "below") \(name(of: usual)) by", value: AssistantResults.money(abs(amount - usualAmount), code: code)))
            }
            return row
        }
    }
    
    // MARK: - Notable
    
    private func notable(in month: Date, section: inout ResultSection) -> [Int] {
        let calendar = snapshot.calendar
        let spends = records(in: month).filter { $0.kind == .spending }
        var rows: [Int] = []
        
        if let row = biggest(in: spends, section: &section) {
            rows.append(row)
        }
        if let row = frequentPlace(in: spends, section: &section) {
            rows.append(row)
        }
        if calendar.monthNumber(of: month) == calendar.monthNumber(of: snapshot.today) - 1 {
            rows += payments(section: &section) + goals(section: &section)
        } else if let interval = calendar.dateInterval(of: .month, for: month) {
            rows += signals.add(Array(signals.rises(in: snapshot.payments, within: interval).prefix(maxRises)), to: &section)
        }
        return rows.reduce(into: []) { unique, row in
            if !unique.contains(row) {
                unique.append(row)
            }
        }
    }
    
    private func payments(section: inout ResultSection) -> [Int] {
        let active = snapshot.payments.filter { AssistantContext.state(of: $0, today: snapshot.today, calendar: snapshot.calendar) == "active" }
        guard !active.isEmpty else { return [] }
        
        let monthly = TotalsCalculator(calendar: snapshot.calendar).summary(of: active, mode: .timeAdjusted, period: .month, today: snapshot.today, convert: snapshot.currency.conversion)
        section.facts.append(ResultFact(label: "active subscriptions and bills", value: .count(active.count)))
        section.facts.append(ResultFact(label: "average cost a month in total, active subscriptions and bills", value: AssistantResults.money(monthly.amount, code: code)))
        return signals.add(Array(signals.rises(in: active).prefix(maxRises)), to: &section) + signals.add(signals.twins(in: active), to: &section)
    }
    
    private func biggest(in spends: [Spend], section: inout ResultSection) -> Int? {
        let priced = spends.compactMap { spend in base(of: spend).map { (spend: spend, amount: $0) } }
        guard
            let biggest = priced.max(by: { $0.amount < $1.amount }),
            let row = AssistantResults.add(row(of: biggest.spend), to: &section)
        else { return nil }
        
        section.facts.append(ResultFact(row: row, label: "biggest one-time expense", value: AssistantResults.money(biggest.amount, code: code)))
        return row
    }
    
    private func frequentPlace(in spends: [Spend], section: inout ResultSection) -> Int? {
        let places = Dictionary(grouping: spends.filter { !$0.note.lettersKey.isEmpty }) { $0.note.lettersKey }
            .sorted { $0.value.count == $1.value.count ? $0.key < $1.key : $0.value.count > $1.value.count }
        guard
            let place = places.first?.value,
            place.count >= frequentVisits,
            let first = place.first,
            let row = AssistantResults.add(ResultRow(name: first.note, codes: ["place"]), to: &section)
        else { return nil }
        
        section.facts.append(ResultFact(row: row, label: "times, the most frequent place", value: .count(place.count)))
        section.facts.append(ResultFact(row: row, label: "total at the most frequent place", value: AssistantResults.money(place.compactMap { base(of: $0) }.reduce(0, +), code: code)))
        return row
    }
    
    private func goals(section: inout ResultSection) -> [Int] {
        let calendar = snapshot.calendar
        let today = snapshot.today
        let calculator = GoalCalculator(calendar: calendar)
        
        return snapshot.goals.filter { !$0.isCompleted }.prefix(maxGoals).compactMap { goal in
            let moves = snapshot.moves.filter { $0.goalID == goal.id }
            let saved = calculator.balance(of: moves, code: goal.currencyCode, exchange: snapshot.currency.exchange).saved
            let status = calculator.status(of: goal, saved: saved, today: today)
            guard let row = AssistantResults.add(ResultRow(name: goal.name, codes: ["goal"]), to: &section, merges: false) else { return nil }
            
            section.facts.append(ResultFact(row: row, label: "saved so far", value: AssistantResults.money(saved, code: goal.currencyCode)))
            if let target = goal.target {
                section.facts.append(ResultFact(row: row, label: "target", value: AssistantResults.money(target, code: goal.currencyCode)))
                section.facts.append(ResultFact(row: row, label: "left", value: AssistantResults.money(max(target - saved, 0), code: goal.currencyCode)))
            }
            
            guard status == .saving, let need = calculator.monthlyNeed(of: goal, saved: saved, today: today), need > 0 else { return row }
            let lately = calculator.monthlyDeposits(moves, code: goal.currencyCode, today: today, exchange: snapshot.currency.exchange)
            
            section.facts.append(ResultFact(row: row, label: "need a month", value: AssistantResults.money(need, code: goal.currencyCode)))
            section.facts.append(ResultFact(row: row, label: "put aside a month lately", value: AssistantResults.money(lately, code: goal.currencyCode)))
            return row
        }
    }
    
    // MARK: - Helpers
    
    private func records(in month: Date) -> [Spend] {
        guard let interval = snapshot.calendar.dateInterval(of: .month, for: month) else { return [] }
        return (snapshot.spends + snapshot.incomes).filter { interval.start <= $0.day && $0.day < interval.end }
    }
    
    private func base(of spend: Spend) -> Decimal? {
        SpendCalculator().baseAmount(of: spend, baseCode: code, convert: snapshot.currency.conversion)
    }
    
    private func title(of key: FlowKey) -> String {
        key.categoryID.flatMap { snapshot.categoryNames[$0] } ?? ""
    }
    
    private func name(of usual: UsualSpending) -> String {
        usual.onlyMonth == nil ? "a usual month" : names(of: usual)
    }
    
    private func label(of side: String, in usual: UsualSpending) -> String {
        usual.onlyMonth == nil ? "usual month \(side), average of \(names(of: usual))" : "\(side) in \(names(of: usual))"
    }
    
    private func names(of usual: UsualSpending) -> String {
        AssistantResults.names(ofMonths: usual.months, calendar: snapshot.calendar)
    }
    
    private func row(of spend: Spend) -> ResultRow {
        let category = spend.categoryID.flatMap { snapshot.categoryNames[$0] }
        return AssistantResults.row(ofRecord: spend.note, what: "one-time expense", category: category)
    }
}
