//
//  ShowPayments.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ShowPayments: AssistantTool {
    private let itemLimit = 20
    private let historyLimit = 5
    
    func run(_ op: AssistantOp, maps: ContextMaps, snapshot: AssistantSnapshot) -> ToolOutput {
        let kinds = op.kinds.filter { $0 == .subscription || $0 == .expense }
        let period = op.period ?? .month
        let mode = op.mode.map { period.modes.contains($0) ? $0 : .stillToPay } ?? .timeAdjusted
        var card = ShowTool.card(.payments, snapshot: snapshot)
        card.query = ShowQuery(mode: mode, period: period)
        
        if op.ref > 0 {
            guard let payment = maps.payments[op.ref].flatMap({ id in snapshot.payments.first { $0.id == id } }) else { return ShowTool.missing(card, op: op) }
            return detail(of: payment, mode: mode, period: period, card: card, op: op, snapshot: snapshot)
        }
        
        let filter = AssistantSelector.Filter(op, snapshot: snapshot)
        let limit = { (amount: Decimal?) in amount.map { MoneyValue(amount: $0, code: filter.code.nonEmpty ?? snapshot.currency.baseCode) } }
        let payments = snapshot.payments.filter { payment in
            (kinds.isEmpty || kinds.contains(CategoryKind(payment.kind))) && filter.isWithinLimits(payment.amount, in: payment.currencyCode)
        }
        
        card.query.kinds = kinds
        card.query.sort = op.sort == .largest || op.sort == .smallest ? op.sort : nil
        card.query.limit = max(op.limit, 0)
        card.query.minAmount = limit(filter.min)
        card.query.maxAmount = limit(filter.max)
        return list(payments, mode: mode, period: period, card: card, op: op, snapshot: snapshot)
    }
    
    // MARK: - List
    
    private func list(_ payments: [Payment], mode: CostMode, period: CostPeriod, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let currency = snapshot.currency
        let query = card.query
        let kinds = query.kinds.isEmpty ? [.subscription, .expense] : query.kinds
        let summary = TotalsCalculator(calendar: snapshot.calendar).summary(
            of: payments.filter { !$0.isArchived },
            mode: mode,
            period: period,
            today: snapshot.today,
            convert: currency.conversion
        )
        let ordered = ordered(payments, by: query.sort == .smallest ? .lowestCost : .highestCost, snapshot: snapshot)
        let shown = query.limit > 0 ? Array(ordered.prefix(query.limit)) : ordered
        let total = AssistantResults.money(summary.amount, code: currency.baseCode)
        let isAverage = mode == .timeAdjusted
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [ResultFact(label: label(of: mode, period: period) + " in total, active ones only", value: total)])
        
        section.facts += counts(of: payments, kinds: kinds, excludedCount: summary.excludedCount, snapshot: snapshot)
        section.facts += [
            query.minAmount.map { ResultFact(label: "minimum amount", value: .money($0)) },
            query.maxAmount.map { ResultFact(label: "maximum amount", value: .money($0)) }
        ].compactMap(\.self)
        card.figures = [
            CardFigure(key: .total, value: total),
            CardFigure(key: .count, value: .count(payments.count)),
            summary.excludedCount > 0 ? CardFigure(key: .noRate, value: .count(summary.excludedCount)) : nil
        ].compactMap(\.self)
        card.items = shown.prefix(itemLimit).map { .payment($0.id) }
        
        for payment in shown {
            guard let row = AssistantResults.add(row(of: payment, snapshot: snapshot), to: &section, merges: false) else { break }
            let figures = figures(of: payment, mode: mode, period: period, snapshot: snapshot)
            let share = isAverage && isActive(payment, snapshot: snapshot) ? share(in: figures, of: summary.amount, row: row) : nil
            section.facts += facts(of: payment, figures: figures, row: row, mode: mode, period: period, snapshot: snapshot) + [share].compactMap(\.self)
        }
        
        let cut = shown.count < ordered.count ? ["\(shown.count) of \(ordered.count) shown"] : []
        section.opLine = ShowTool.line(.payments, op: op, parts: [
            AssistantResults.kinds(kinds),
            label(of: mode, period: period),
            "rows by average cost, \(query.sort == .smallest ? "low to high" : "high to low"), paused last"
        ] + cut)
        return ShowTool.output(card, section: section, isEmpty: payments.isEmpty)
    }
    
    private func counts(of payments: [Payment], kinds: [CategoryKind], excludedCount: Int, snapshot: AssistantSnapshot) -> [ResultFact] {
        let words = AssistantResults.listed(kinds.map { KindCode($0).word })
        let active = payments.filter { isActive($0, snapshot: snapshot) }
        let counts = [
            ("paused \(words)", payments.filter(\.isArchived).count),
            ("active \(words) without a price, not in the total", active.filter { $0.amount == nil }.count),
            ("\(words) without a rate, left out of the total", excludedCount)
        ]
        return [ResultFact(label: "active \(words)", value: .count(active.count))]
            + counts.filter { $0.1 > 0 }.map { ResultFact(label: $0.0, value: .count($0.1)) }
    }
    
    private func share(in figures: [CardFigure], of total: Decimal, row: Int) -> ResultFact? {
        guard total > 0, case .money(let cost)? = figures.first(where: { $0.key == .cost })?.value else { return nil }
        return ResultFact(row: row, label: "share of the total", value: .percent(cost.amount.percent(of: total)))
    }
    
    // MARK: - One Payment
    
    private func detail(of payment: Payment, mode: CostMode, period: CostPeriod, card: ShowCard, op: AssistantOp, snapshot: AssistantSnapshot) -> ToolOutput {
        let calendar = snapshot.calendar
        let history = PaymentHistoryCalculator(calendar: calendar).history(of: payment, today: snapshot.today)
        let remaining = payment.isArchived ? nil : RecurrenceCalculator(calendar: calendar).remainingDueDates(for: payment, from: snapshot.today)
        let money = { (amount: Decimal) in AssistantResults.money(amount, code: payment.currencyCode) }
        var figures = figures(of: payment, mode: mode, period: period, snapshot: snapshot)
        var card = card
        var section = ResultSection(opLine: "", rows: [], facts: [])
        
        if let end = endDate(of: payment, calendar: calendar) {
            figures.append(CardFigure(key: .endDate, value: .day(calendar.dayString(from: end))))
        }
        if let remaining {
            figures.append(CardFigure(key: .chargesLeft, value: .count(remaining.count)))
        }
        if let remaining, let amount = payment.amount {
            figures.append(CardFigure(key: .sumLeft, value: money(amount * Decimal(remaining.count))))
        }
        if let total = history.totalSpent {
            figures.append(CardFigure(key: .totalPaid, value: money(total)))
        }
        
        let row = AssistantResults.add(row(of: payment, snapshot: snapshot), to: &section)
        section.facts = facts(of: payment, figures: figures, row: row, mode: mode, period: period, snapshot: snapshot)
        section.opLine = ShowTool.line(.payments, op: op, parts: row.map { [AssistantResults.handle(of: $0)] } ?? [])
        card.target = .payment(payment.id)
        card.figures = figures
        card.items = history.entries.filter { !$0.isUpcoming }.prefix(historyLimit).map { .charge(payment: payment.id, day: calendar.dayString(from: $0.date)) }
        return ShowTool.output(card, section: section)
    }
    
    // MARK: - Facts
    
    private func figures(of payment: Payment, mode: CostMode, period: CostPeriod, snapshot: AssistantSnapshot) -> [CardFigure] {
        let calendar = snapshot.calendar
        let today = snapshot.today
        let currency = snapshot.currency
        let cost = TotalsCalculator(calendar: calendar).cost(of: payment, mode: mode, period: period, today: today, convert: currency.conversion)
        let next = payment.isArchived ? nil : RecurrenceCalculator(calendar: calendar).nextDueDate(for: payment, from: payment.settledEnd(today: today, calendar: calendar))
        
        return [
            CardFigure(key: .status, value: .text(AssistantContext.state(of: payment, today: today, calendar: calendar))),
            cost.map { CardFigure(key: .cost, value: AssistantResults.money($0, code: currency.baseCode)) },
            next.map { CardFigure(key: .nextCharge, value: .day(calendar.dayString(from: $0))) }
        ].compactMap(\.self)
    }
    
    private func facts(of payment: Payment, figures: [CardFigure], row: Int?, mode: CostMode, period: CostPeriod, snapshot: AssistantSnapshot) -> [ResultFact] {
        let calendar = snapshot.calendar
        var facts = figures.flatMap { figure -> [ResultFact] in
            guard figure.key == .cost else { return ShowTool.facts(of: [figure], row: row, currency: snapshot.currency) }
            return [ResultFact(row: row, label: label(of: mode, period: period), value: figure.value)]
        }
        
        if let amount = payment.amount {
            let prices = AssistantResults.money(amount, code: payment.currencyCode, label: "price", row: row, currency: snapshot.currency)
            facts += prices.prefix(1) + prices.dropFirst().filter { price in !figures.contains { $0.value == price.value } }
        }
        if let latest = payment.pastPrices.max(by: { $0.end < $1.end }), let before = latest.amount, before != payment.amount {
            facts.append(ResultFact(row: row, label: "previous price", value: AssistantResults.money(before, code: payment.currencyCode)))
            if let now = payment.amount {
                facts.append(ResultFact(row: row, label: "price \(now > before ? "above" : "below") the previous price by", value: AssistantResults.money(abs(now - before), code: payment.currencyCode)))
            }
            facts.append(ResultFact(row: row, label: "price changed on", value: .day(calendar.dayString(from: latest.end))))
        }
        
        return facts
    }
    
    private func row(of payment: Payment, snapshot: AssistantSnapshot) -> ResultRow {
        let state = isActive(payment, snapshot: snapshot) ? [] : [AssistantContext.state(of: payment, today: snapshot.today, calendar: snapshot.calendar)]
        return ResultRow(name: payment.name, codes: [KindCode(payment.kind).rawValue, payment.cycle.rawValue] + state + (payment.isArchived ? ["not in the total"] : []))
    }
    
    private func isActive(_ payment: Payment, snapshot: AssistantSnapshot) -> Bool {
        AssistantContext.state(of: payment, today: snapshot.today, calendar: snapshot.calendar) == "active"
    }
    
    private func ordered(_ payments: [Payment], by sort: PaymentSort, snapshot: AssistantSnapshot) -> [Payment] {
        let calendar = snapshot.calendar
        let today = snapshot.today
        let recurrence = RecurrenceCalculator(calendar: calendar)
        let sorted = PaymentSorter(calendar: calendar).sorted(payments, by: sort, today: today, convert: snapshot.currency.conversion) { payment in
            recurrence.nextDueDate(for: payment, from: payment.settledEnd(today: today, calendar: calendar))
        }
        let open = sorted.filter { !$0.isArchived }
        return open.filter { isActive($0, snapshot: snapshot) } + open.filter { !isActive($0, snapshot: snapshot) } + sorted.filter(\.isArchived)
    }
    
    private func endDate(of payment: Payment, calendar: Calendar) -> Date? {
        guard let last = payment.lastBillDate else { return nil }
        
        var scheduled = payment
        scheduled.pauses = []
        return RecurrenceCalculator(calendar: calendar).lastDueDate(for: scheduled) ?? last
    }
    
    private func label(of mode: CostMode, period: CostPeriod) -> String {
        let span = period == .day ? "today" : "this \(period.rawValue)"
        
        return switch mode {
        case .timeAdjusted: "average cost a \(period.rawValue)"
        case .stillToPay: "left to pay \(span)"
        case .billedSoFar: "paid so far \(span)"
        }
    }
}
