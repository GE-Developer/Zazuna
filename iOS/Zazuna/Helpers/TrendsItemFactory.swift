//
//  TrendsItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct TrendsItemFactory {
    private var incomeTitle: String {
        L10n("Income.title")
    }
    
    private var outflowTitle: String {
        L10n("Trends.outflow")
    }
    
    let code: String
    let categories: [PaymentCategory]
    let formatter: CashflowFormatter
    
    private let calculator = CashflowCalculator()
    private let shareCalculator = ShareCalculator()
    private let outflowKinds: [CategoryKind] = [.spending, .expense, .subscription]
    
    func content(
        of months: [FlowMonth],
        lockedCount: Int,
        selection: Date?,
        side: CashflowSide,
        focusID: String?,
        selectedKey: FlowKey?,
        today: Date
    ) -> TrendsContent {
        let open = months.dropFirst(lockedCount)
        let selection = selection.flatMap { date in open.contains { $0.start == date } ? date : nil }
        let measured = selection.flatMap { date in open.firstIndex { $0.start == date } }.map { open[$0...$0] } ?? open
        let shares = shares(of: measured, side: side)
        let share = ShareGroup(shares: shares).share(id: focusID)
        let focus = focus(in: open, side: side, shares: shares, share: share, selectedKey: selectedKey)
        let isLocked = lockedCount > 0 && open.isEmpty
        let isPartial = lockedCount > 0 && selection == nil && !open.isEmpty
        
        return TrendsContent(
            chart: CashflowChartFactory(formatter: formatter).chart(
                of: months,
                lockedCount: lockedCount,
                focus: focus,
                selection: selection,
                spoken: { spoken($0, focus: focus) },
                lockedText: L10n("Trends.premium"),
                today: today
            ),
            values: isLocked ? [] : values(of: measured, focus: focus, side: side, period: isPartial ? tilePeriod(of: open) : nil),
            shares: shares,
            rows: rows(of: measured, side: side, shares: shares, share: share, selectedKey: selectedKey),
            omitted: calculator.omitted(in: measured),
            title: focus?.title ?? L10n("Trends.chart"),
            summary: isLocked ? L10n("Trends.closed") : summary(of: measured, focus: focus, period: isPartial ? period(of: open) : nil),
            isLocked: isLocked
        )
    }
    
    func shares(of months: ArraySlice<FlowMonth>, side: CashflowSide) -> [CostShare] {
        switch side {
        case .outflow:
            let slices: [ShareCalculator.Slice] = outflowKinds.map { kind in
                (id: kind.rawValue, title: title(of: kind), color: color(of: kind), amount: total(of: months) { $0.kind == kind })
            }
            return shareCalculator.shares(inOrder: slices.filter { $0.amount > 0 })
        case .income:
            let slices: [ShareCalculator.Slice] = keys(in: months).filter { $0.kind == .income }.map { key in
                (id: key.shareID, title: title(of: key), color: .category(index: category(of: key)?.colorIndex), amount: total(of: months) { $0 == key })
            }
            return shareCalculator.shares(slices, otherTitle: PaymentCategory.noCategoryTitle)
        }
    }
    
    func focus(
        in months: ArraySlice<FlowMonth>,
        side: CashflowSide,
        shares: [CostShare],
        share: CostShare?,
        selectedKey: FlowKey?
    ) -> FlowFocus? {
        let keys = keys(in: months)
        
        if let selectedKey, keys.contains(selectedKey) {
            return FlowFocus(title: title(of: selectedKey), color: color(of: selectedKey, side: side, shares: shares), keys: [selectedKey])
        }
        
        guard let share else { return nil }
        
        let group = ShareGroup(shares: shares)
        return FlowFocus(title: share.title, color: share.color, keys: Set(keys.filter { contains($0, in: share, side: side, group: group) }))
    }
    
    func values(of months: ArraySlice<FlowMonth>, focus: FlowFocus?, side: CashflowSide, period: String? = nil) -> [FlowTile] {
        if let focus {
            let amount = total(of: months, where: { focus.contains($0) })
            
            return [FlowTile(
                id: "focus",
                title: focus.title,
                color: focus.color,
                marker: .dot,
                amount: side == .income ? formatter.signed(amount, code: code) : formatter.plain(amount, code: code),
                isIncome: side == .income,
                period: period,
                isClearable: true
            )]
        }
        
        return [
            FlowTile(
                id: "income",
                title: incomeTitle,
                color: .income,
                marker: .dot,
                amount: formatter.signed(calculator.total(of: months) { $0.income.amount }, code: code),
                isIncome: true,
                period: period,
                note: setAsideText(of: months)
            ),
            FlowTile(
                id: "outflow",
                title: outflowTitle,
                color: .outflow,
                marker: .square,
                amount: formatter.plain(calculator.total(of: months) { $0.outgoing.amount }, code: code),
                isIncome: false,
                period: period
            )
        ]
    }
    
    func rows(
        of months: ArraySlice<FlowMonth>,
        side: CashflowSide,
        shares: [CostShare],
        share: CostShare?,
        selectedKey: FlowKey?
    ) -> [FlowRowItem] {
        let group = ShareGroup(shares: shares)
        let keys = keys(in: months).filter { key in
            side == .income ? key.kind == .income : outflowKinds.contains(key.kind)
        }
        let shown = keys.filter { key in share.map { contains(key, in: $0, side: side, group: group) } ?? true }
        let amounts = Dictionary(uniqueKeysWithValues: keys.map { key in (key, total(of: months) { $0 == key }) })
        let sideTotal = amounts.values.reduce(0, +)
        
        return sorted(shown, amounts: amounts).map { key in
            let amount = amounts[key, default: 0]
            let name = title(of: key)
            let percent = formatter.percent(amount, of: sideTotal)
            let subtitle = side == .income ? nil : title(of: key.kind)
            let money = side == .income ? formatter.signed(amount, code: code) : formatter.plain(amount, code: code)
            
            return FlowRowItem(
                id: "\(key.kind.rawValue)-\(key.shareID)",
                key: key,
                title: name,
                subtitle: subtitle,
                percent: percent,
                category: category(of: key),
                color: color(of: key, side: side, shares: shares),
                amount: money,
                isIncome: side == .income,
                isSelected: key == selectedKey,
                accessibilityLabel: [name, subtitle, money.full, percent].compactMap(\.self).joined(separator: ", ")
            )
        }
    }
    
    // MARK: - Texts
    
    private func summary(of months: ArraySlice<FlowMonth>, focus: FlowFocus?, period: String?) -> String {
        let text = focus.map { focus in "\(focus.title), \(formatter.plain(total(of: months, where: { focus.contains($0) }), code: code).full)" }
            ?? spoken(
                income: calculator.total(of: months) { $0.income.amount },
                outflow: calculator.total(of: months) { $0.outgoing.amount }
            )
        
        return period.map { "\($0), \(text)" } ?? text
    }
    
    private func period(of months: ArraySlice<FlowMonth>) -> String? {
        months.first.flatMap { first in months.last.map { formatter.period(from: first.start, to: $0.start) } }
    }
    
    private func tilePeriod(of months: ArraySlice<FlowMonth>) -> String {
        L10n("\(months.count) Trends.tile.months")
    }
    
    private func setAsideText(of months: ArraySlice<FlowMonth>) -> String? {
        let amount = calculator.total(of: months) { $0.setAside }
        guard amount > 0 else { return nil }
        return String(format: L10n("Trends.setAside"), formatter.plain(amount, code: code).full)
    }
    
    private func spoken(_ month: FlowMonth, focus: FlowFocus?) -> String {
        guard let focus else {
            let text = spoken(income: month.income.amount, outflow: month.outgoing.amount)
            return setAsideText(of: [month][...]).map { "\(text), \($0)" } ?? text
        }
        
        return "\(focus.title), \(formatter.plain(month.amount(where: { focus.contains($0) }), code: code).full)"
    }
    
    private func spoken(income: Decimal, outflow: Decimal) -> String {
        String(
            format: L10n("Trends.summary"),
            formatter.plain(income, code: code).full,
            formatter.plain(outflow, code: code).full
        )
    }
    
    // MARK: - Keys
    
    private func total(of months: ArraySlice<FlowMonth>, where isIncluded: (FlowKey) -> Bool) -> Decimal {
        calculator.total(of: months) { $0.amount(where: isIncluded) }
    }
    
    private func sorted(_ keys: [FlowKey], amounts: [FlowKey: Decimal]) -> [FlowKey] {
        let titles = Dictionary(uniqueKeysWithValues: keys.map { ($0, title(of: $0)) })
        
        return keys.sorted { first, second in
            guard amounts[first] == amounts[second] else { return amounts[first, default: 0] > amounts[second, default: 0] }
            return titles[first, default: ""].localizedStandardCompare(titles[second, default: ""]) == .orderedAscending
        }
    }
    
    private func contains(_ key: FlowKey, in share: CostShare, side: CashflowSide, group: ShareGroup) -> Bool {
        switch side {
        case .outflow: key.kind.rawValue == share.id
        case .income: key.kind == .income && group.contains(key.shareID, in: share)
        }
    }
    
    private func keys(in months: ArraySlice<FlowMonth>) -> [FlowKey] {
        Array(Set(months.flatMap(\.amounts.keys)))
    }
    
    private func category(of key: FlowKey) -> PaymentCategory? {
        categories.first { $0.id == key.categoryID }
    }
    
    private func title(of key: FlowKey) -> String {
        category(of: key)?.title ?? PaymentCategory.noCategoryTitle
    }
    
    private func color(of key: FlowKey, side: CashflowSide, shares: [CostShare]) -> ShareColor {
        guard side == .income, shares.count > 1 else { return .category(index: category(of: key)?.colorIndex) }
        return shares.first { !$0.isOther && $0.id == key.shareID }?.color ?? .category(index: nil)
    }
    
    private func title(of kind: CategoryKind) -> String {
        kind.paymentKind.map { PaymentsSegment($0).title } ?? PaymentsSegment.spends.title
    }
    
    private func color(of kind: CategoryKind) -> ShareColor {
        switch kind {
        case .subscription: .tone(.peach)
        case .expense: .tone(.caramel)
        case .spending, .income: .tone(.hamster)
        }
    }
}
