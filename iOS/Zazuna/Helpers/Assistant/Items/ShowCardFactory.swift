//
//  ShowCardFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ShowCardFactory {
    private var money: MoneyFormatter {
        MoneyFormatter(locale: locale)
    }
    
    private var dates: IncomeDateFormatter {
        IncomeDateFormatter(calendar: calendar, locale: locale)
    }
    
    private var asked: AskedCardFactory {
        AskedCardFactory(locale: locale, calendar: calendar, now: now, values: values)
    }
    
    let locale: Locale
    let calendar: Calendar
    let now: Date
    let rows: CardRowFactory
    let ops: CardOpFactory
    let ages: CardAgeFormatter
    let values: CardValueFormatter
    
    private let plans = IncomePlanStore.shared
    private let imports = ImportHistoryStore.shared
    private let balance = BalanceSettings.shared
    private let balanceRecords = BalanceStore.shared
    private let incomeItems = IncomeItemFactory()
    private let titles = CommonTitles()
    private let rowLimit = 20
    private let longCount = 5
    private let shortCount = 3
    
    func item(for card: ShowCard, id: UUID) -> ShowCardItem {
        card.isBalanceOff ? balanceOff(card, id: id) : shown(card, id: id)
    }
    
    // MARK: - Cards
    
    private func balanceOff(_ card: ShowCard, id: UUID) -> ShowCardItem {
        let title = L10n("Balance.title")
        let sections = sections(of: card)
        guard !balance.isOn else {
            let refresh = ops.show(card).map { CardRefreshItem(text: title, title: L10n("Assistant.refresh"), op: $0) }
            return ShowCardItem(id: id, summary: summary(of: sections) ?? title, sections: sections, shownCount: shortCount, refresh: refresh)
        }
        
        let text = L10n("Assistant.balanceOff")
        let verb = L10n("Assistant.turnOn")
        return ShowCardItem(
            id: id,
            summary: [text, summary(of: sections)].compactMap(\.self).joined(separator: " "),
            sections: sections,
            shownCount: shortCount,
            emptyText: text,
            turnOn: CardButtonItem(title: verb, label: "\(verb) \(title)", tap: .turnOnBalance, isProminent: true)
        )
    }
    
    private func shown(_ card: ShowCard, id: UUID) -> ShowCardItem {
        let target = card.target.map { rows.item(for: $0) }
        guard target?.isDeleted != true else { return ShowCardItem(id: id, summary: L10n("Assistant.deleted"), target: target) }
        guard target?.isLocked != true else { return ShowCardItem(id: id, summary: target?.name ?? "", target: target) }
        
        let sections = sections(of: card)
        guard target != nil || !sections.isEmpty else {
            let text = emptyText(of: card)
            return ShowCardItem(id: id, summary: text, emptyText: text, refresh: refresh(card))
        }
        
        return ShowCardItem(
            id: id,
            summary: [target?.name, summary(of: sections)].compactMap(\.self).joined(separator: ", "),
            target: target,
            sections: sections,
            shownCount: shownCount(of: card),
            refresh: refresh(card)
        )
    }
    
    private func summary(of sections: [ShowSectionItem]) -> String? {
        sections.flatMap { [$0.verdict, $0.title, $0.total?.spokenText] + $0.notes }.compactMap(\.self).joined(separator: ", ").nonEmpty
    }
    
    private func shownCount(of card: ShowCard) -> Int {
        guard card.target == nil else { return longCount }
        
        return switch card.type {
        case .goals, .debts, .assets, .balance, .outlook: shortCount
        case .payments, .plans, .expected, .upcoming, .categories, .imports, .worth, .rate, .signals: longCount
        case .settings: rowLimit
        }
    }
    
    private func refresh(_ card: ShowCard) -> CardRefreshItem? {
        guard card.type != .settings, card.type != .imports else { return nil }
        guard card.type != .debts || card.target != nil || card.query.debtKind != nil else { return nil }
        return ages.refresh(day: card.day, op: ops.show(card))
    }
    
    // MARK: - Sections
    
    private func sections(of card: ShowCard) -> [ShowSectionItem] {
        let rows = rowItems(of: card)
        switch card.type {
        case .signals: return signalSections(of: card, rows: rows)
        case .worth: return worthSections(of: card)
        default: break
        }
        
        guard let head = asked.head(of: card) else {
            return card.target == nil ? listSections(of: card, rows: rows) : detailSections(of: card, rows: rows)
        }
        return [section(
            verdict: head.verdict,
            title: head.title,
            total: head.total,
            notes: head.notes + notes(of: card),
            period: head.period,
            figures: figures(of: card),
            rows: rows,
            stored: storedCount(of: card)
        )]
    }
    
    private func listSections(of card: ShowCard, rows: [CardRowItem]) -> [ShowSectionItem] {
        guard !rows.isEmpty else { return [] }
        
        return [section(
            title: listTitle(of: card),
            total: listTotal(of: card),
            notes: notes(of: card),
            period: asked.upcomingPeriod(of: card),
            figures: figures(of: card),
            rows: rows,
            stored: storedCount(of: card),
            screen: screen(of: card),
            screenTitle: card.type == .settings ? L10n("PaymentForm.Notifications.openSettings") : nil
        )]
    }
    
    private func detailSections(of card: ShowCard, rows: [CardRowItem]) -> [ShowSectionItem] {
        let net = card.money(.net)
        let notes = notes(of: card)
        let figures = figures(of: card)
        guard net != nil || !notes.isEmpty || !figures.isEmpty || !rows.isEmpty else { return [] }
        
        return [section(
            title: net.map { _ in ledgerPeriod(of: card) },
            total: net.map { money.signedStrings($0.amount, code: $0.code) },
            notes: notes,
            figures: figures,
            rows: rows
        )]
    }
    
    private func worthSections(of card: ShowCard) -> [ShowSectionItem] {
        let worth = card.money(.netWorth).map {
            section(title: L10n("Assistant.netWorth"), total: values.strings($0), notes: notes(of: card), figures: figures(of: card), rows: [])
        }
        let lent = card.money(.lent).map { section(id: 1, title: DebtKind.lent.title, total: values.strings($0), notes: [], rows: []) }
        return [worth, lent].compactMap(\.self)
    }
    
    private func signalSections(of card: ShowCard, rows: [CardRowItem]) -> [ShowSectionItem] {
        var left = rows[...]
        var sections: [ShowSectionItem] = []
        
        for figure in card.figures {
            guard let title = signalTitle(of: figure.key), case .count(let count) = figure.value else { continue }
            
            let items = left.prefix(min(count, ShowSignals.groupLimit))
            left = left.dropFirst(items.count)
            sections.append(section(
                id: sections.count,
                title: title,
                notes: [],
                rows: items.map { figure.key == .risen ? risen($0) : $0 },
                stored: count
            ))
        }
        return sections
    }
    
    private func signalTitle(of key: CardFigureKey) -> String? {
        switch key {
        case .risen: L10n("Assistant.signal.risen")
        case .twins: L10n("Assistant.signal.twins")
        case .repeats: L10n("Assistant.signal.repeats")
        case .overdueGoals: L10n("Assistant.signal.goals")
        case .overdueDebts: L10n("Assistant.signal.debts")
        case .unpriced: L10n("Assistant.signal.unpriced")
        default: nil
        }
    }
    
    private func risen(_ row: CardRowItem) -> CardRowItem {
        guard
            case .payment(let item, _) = row.content,
            let latest = item.payment.pastPrices.max(by: { $0.end < $1.end }),
            let before = latest.amount
        else { return row }
        
        let price = values.strings(MoneyValue(amount: before, code: item.payment.currencyCode)).full
        let text = String(format: L10n("Assistant.signal.priceBefore"), price, dates.dayText(latest.end, today: now))
        return CardRowItem(id: row.id, ref: row.ref, name: row.name, content: .payment(item, subtitle: text))
    }
    
    private func section(
        id: Int = 0,
        verdict: String? = nil,
        title: String? = nil,
        total: MoneyStrings? = nil,
        notes: [String],
        period: CardPeriodItem? = nil,
        figures: [CardFigureItem] = [],
        rows: [CardRowItem],
        stored: Int = 0,
        screen: LinkCard? = nil,
        screenTitle: String? = nil
    ) -> ShowSectionItem {
        let showAll = L10n("Assistant.showAll")
        let hasMore = stored > rows.count
        
        return ShowSectionItem(
            id: id,
            verdict: verdict,
            title: title,
            total: total,
            notes: notes,
            period: period,
            figures: figures,
            rows: rows,
            moreTitle: hasMore ? L10n("Assistant.showMore") : String(format: showAll, rows.count),
            leftNote: hasMore && screen == nil ? String(format: L10n("Assistant.countOf"), rows.count, stored) : nil,
            screen: hasMore || screenTitle != nil ? screen : nil,
            screenTitle: screenTitle ?? String(format: showAll, stored)
        )
    }
    
    private func side(of card: ShowCard) -> DebtKind {
        card.query.debtKind ?? .borrowed
    }
    
    private func storedCount(of card: ShowCard) -> Int {
        guard card.type != .balance else { return balanceRecords.records.count }
        
        return card.figures.lazy.compactMap { figure -> Int? in
            guard figure.key == .count, case .count(let count) = figure.value else { return nil }
            return count
        }.first ?? 0
    }
    
    private func screen(of card: ShowCard) -> LinkCard? {
        let kinds = card.query.kinds
        
        return switch card.type {
        case .payments where kinds == [.subscription]: LinkCard(screen: .subscriptions)
        case .payments where kinds == [.expense]: LinkCard(screen: .bills)
        case .plans, .expected: LinkCard(screen: .regularIncome)
        case .goals: LinkCard(screen: .goals)
        case .debts: LinkCard(screen: AssistantScreen(side(of: card)))
        case .assets: LinkCard(screen: .assets)
        case .balance: LinkCard(screen: .balance)
        case .categories where kinds.count == 1: LinkCard(screen: .categories, kind: kinds.first)
        case .settings: LinkCard(screen: .settings)
        case .imports: LinkCard(screen: .imports)
        case .payments, .upcoming, .categories, .outlook, .worth, .rate, .signals: nil
        }
    }
    
    // MARK: - Totals
    
    private func listTitle(of card: ShowCard) -> String {
        switch card.type {
        case .payments: (card.query.mode ?? .timeAdjusted).title(for: card.query.period ?? .month)
        case .plans: CostMode.timeAdjusted.title(for: card.query.period ?? .month)
        case .expected: L10n("Income.expected")
        case .upcoming: CostMode.stillToPay.title
        case .goals: L10n("Goals.saved")
        case .debts: side(of: card).title
        case .assets: L10n("Assets.total")
        case .balance: L10n("Balance.title")
        case .categories: L10n("PaymentForm.categories")
        case .settings: titles.settings
        case .imports: L10n("Import.history")
        case .outlook, .worth, .rate, .signals: ""
        }
    }
    
    private func listTotal(of card: ShowCard) -> MoneyStrings? {
        let key: CardFigureKey? = switch card.type {
        case .payments, .plans, .upcoming: .total
        case .expected: .expected
        case .goals: .saved
        case .debts: .left
        case .assets: .value
        case .balance: .balance
        case .categories, .settings, .imports, .outlook, .worth, .rate, .signals: nil
        }
        return key.flatMap { card.money($0) }.map { value in
            switch card.type {
            case .payments, .plans: money.strings(value.amount, code: value.code)
            case .goals, .debts, .assets: money.roundedStrings(value.amount, code: value.code)
            default: values.strings(value)
            }
        }
    }
    
    private func notes(of card: ShowCard) -> [String] {
        card.figures.compactMap { figure -> String? in
            switch (figure.key, figure.value) {
            case (.target, .money(let target)) where card.target == nil:
                String(format: L10n("Goals.of"), money.roundedStrings(target.amount, code: target.code).full)
            case (.left, .money(let left)) where card.type == .goals && left.amount > 0:
                String(format: L10n("Goals.left"), money.roundedStrings(left.amount, code: left.code).full)
            case (.reachedOn, .day(let day)):
                dated(L10n("Goals.reached.on"), day: day)
            case (.repaid, .money(let repaid)) where repaid.amount > 0:
                String(format: L10n("Debts.repaid.amount"), values.strings(repaid).full)
            case (.repaidOn, .day(let day)):
                dated(L10n("Debts.repaid.on"), day: day)
            case (.noRate, .count(let count)):
                CostSummary.excludedText(count: count)
            case (.yield, .percent(let percent)) where card.query.from.isEmpty:
                yieldText(percent)
            default:
                nil
            }
        } + [
            card.query.minAmount.map { String(format: L10n("Assistant.atLeast"), values.strings($0).full) },
            card.query.maxAmount.map { String(format: L10n("Assistant.upTo"), values.strings($0).full) },
            planNote(of: card)
        ].compactMap(\.self)
    }
    
    private func planNote(of card: ShowCard) -> String? {
        guard case .plan(let id)? = card.target else { return nil }
        return plans.plan(id: id).flatMap { incomeItems.setAsideText(of: $0) }
    }
    
    // MARK: - Figures
    
    private func figures(of card: ShowCard) -> [CardFigureItem] {
        card.figures.enumerated().compactMap { index, figure -> CardFigureItem? in
            switch (figure.key, figure.value) {
            case (.cost, .money(let cost)):
                CardFigureItem(id: index, title: (card.query.mode ?? .timeAdjusted).title(for: card.query.period ?? .month), amount: values.strings(cost))
            case (.nextCharge, .day(let day)):
                CardFigureItem(id: index, title: L10n("PaymentDetail.nextPayment"), text: values.text(.day(day)))
            case (.nextIncome, .day(let day)):
                CardFigureItem(id: index, title: L10n("Income.next"), text: values.text(.day(day)))
            case (.endDate, .day(let day)):
                CardFigureItem(id: index, title: L10n("PaymentForm.lastBillDate"), text: values.text(.day(day)))
            case (.chargesLeft, .count(let count)):
                CardFigureItem(id: index, title: L10n("\(count) PaymentDetail.remaining"), amount: card.money(.sumLeft).map { values.strings($0) })
            case (.totalPaid, .money(let paid)):
                CardFigureItem(id: index, title: L10n("PaymentDetail.totalSpent"), amount: values.strings(paid))
            case (.share, .percent(let percent)):
                CardFigureItem(id: index, title: L10n("Assistant.assetShare"), text: percentText(percent))
            case (.net, .money(let net)) where card.target == nil:
                CardFigureItem(id: index, title: ledgerPeriod(of: card), amount: money.signedStrings(net.amount, code: net.code))
            case (.income, .money(let income)):
                CardFigureItem(id: index, title: card.type == .upcoming ? L10n("Income.expected") : L10n("Ledger.tile.income"), amount: values.strings(income))
            case (.expense, .money(let expense)):
                CardFigureItem(id: index, title: L10n("Ledger.tile.expense"), amount: values.strings(expense))
            case (.yield, .percent(let percent)) where !card.query.from.isEmpty:
                CardFigureItem(id: index, title: L10n("Ledger.trend.lead"), text: yieldText(percent))
            case (.ownCost, .money(let cost)):
                CardFigureItem(id: index, title: L10n("Ledger.trend.owning"), text: "\(money.roundedStrings(cost.amount, code: cost.code).full) \(L10n("Ledger.trend.monthly"))")
            case (.assets, .money(let assets)):
                CardFigureItem(id: index, title: L10n("Tab.assets"), amount: values.strings(assets))
            case (.balance, .money(let balance)) where card.type == .worth:
                CardFigureItem(id: index, title: L10n("Balance.title"), amount: values.strings(balance))
            case (.debts, .money(let debts)):
                CardFigureItem(id: index, title: DebtKind.borrowed.title, amount: values.strings(MoneyValue(amount: -debts.amount, code: debts.code)))
            default:
                asked.figure(figure, id: index, in: card)
            }
        }
    }
    
    private func yieldText(_ percent: Int) -> String {
        String(format: L10n("Ledger.trend.yield"), percentText(percent))
    }
    
    private func percentText(_ percent: Int) -> String {
        PercentFormatter(locale: locale).percent(Double(percent) / 100)
    }
    
    private func ledgerPeriod(of card: ShowCard) -> String {
        guard let from = calendar.date(fromDay: card.query.from), let to = calendar.date(fromDay: card.query.to) else { return L10n("Ledger.trend.lead") }
        return CardPeriodFormatter(locale: locale, calendar: calendar, now: now).title(from: from, to: to, day: calendar.date(fromDay: card.day) ?? now)
    }
    
    // MARK: - Rows
    
    private func rowItems(of card: ShowCard) -> [CardRowItem] {
        switch card.type {
        case .settings: SettingRowFactory().items()
        case .imports: imports.records.prefix(rowLimit).enumerated().map { importRow($0.element, id: $0.offset) }
        default: card.target.map { rows.detailItems(for: card.items, of: $0) } ?? rows.items(for: card.items, namesParent: card.type != .debts)
        }
    }
    
    private func importRow(_ record: ImportRecord, id: Int) -> CardRowItem {
        let title = DayFormatter(locale: locale).stringWithTime(record.date)
        return CardRowItem(id: id, ref: nil, name: title, content: .record(title: title, subtitle: L10n("\(record.count) Import.records")))
    }
    
    private func emptyText(of card: ShowCard) -> String {
        guard !card.figures.isEmpty || [.balance, .imports, .rate, .worth, .signals].contains(card.type) else { return titles.noResults }
        
        switch card.type {
        case .payments:
            guard card.query.minAmount == nil, card.query.maxAmount == nil else { return titles.noResults }
            
            let kinds = card.query.kinds.compactMap(\.paymentKind)
            return (kinds.isEmpty ? PaymentKind.allCases : kinds).map(\.emptyTitle).joined(separator: "\n")
        case .plans: return L10n("Income.Plans.Empty.title")
        case .expected, .upcoming: return L10n("Chat.nothingFound")
        case .goals: return L10n("Goals.Empty.title")
        case .debts: return card.query.debtKind?.emptyTitle ?? L10n("Debts.Empty.title")
        case .assets, .worth: return L10n("Assets.Empty.title")
        case .balance: return L10n("Balance.empty.spoken")
        case .categories: return L10n("Categories.Empty.title")
        case .rate: return L10n("Assets.noRate")
        case .signals: return L10n("Assistant.nothingUnusual")
        case .settings, .outlook: return titles.noResults
        case .imports: return L10n("Assistant.importsElsewhere")
        }
    }
    
    // MARK: - Texts
    
    private func dated(_ format: String, day: String) -> String? {
        calendar.date(fromDay: day).map { String(format: format, dates.dayText($0, today: now)) }
    }
}
