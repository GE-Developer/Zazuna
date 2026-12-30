//
//  AssetLedgerCalculator.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssetLedgerCalculator {
    typealias Exchange = ConversionCalculator.Exchange
    
    var calendar = Calendar.zazuna
    
    private let yearMonths = 12
    private let shareCalculator = ShareCalculator()
    private let conversion = ConversionCalculator()
    
    // MARK: - Amounts
    
    func amount(of entry: AssetEntry, in code: String, exchange: Exchange) -> Decimal? {
        conversion.amount(of: entry, in: code, exchange: exchange)
    }
    
    func snapshot(of entry: AssetEntry, assetCode: String, exchange: Exchange) -> AssetEntry {
        var entry = entry
        entry.assetCode = assetCode
        entry.assetAmount = conversion.snapshot(of: entry.amount, from: entry.currencyCode, to: assetCode, exchange: exchange)
        return entry
    }
    
    func summary(of entries: [AssetEntry], code: String, exchange: Exchange) -> LedgerSummary {
        entries.reduce(into: LedgerSummary()) { summary, entry in
            guard let amount = amount(of: entry, in: code, exchange: exchange) else {
                summary.excludedCount += 1
                return
            }
            
            switch entry.kind {
            case .income: summary.income += amount
            case .expense: summary.expense += amount
            }
        }
    }
    
    func expenses(of entries: [AssetEntry], code: String, exchange: Exchange) -> [(category: AssetEntryCategory, amount: Decimal)] {
        Dictionary(grouping: entries.filter { $0.kind == .expense }, by: \.category).map { category, entries in
            (
                category: category,
                amount: entries.compactMap { amount(of: $0, in: code, exchange: exchange) }.reduce(0, +)
            )
        }
    }
    
    func shareGroup(
        of entries: [AssetEntry],
        code: String,
        otherTitle: String,
        title: (AssetEntryCategory) -> String,
        exchange: Exchange
    ) -> ShareGroup {
        let spent = entries.filter { $0.kind == .expense }
        let slices = expenses(of: spent, code: code, exchange: exchange).map {
            (
                id: $0.category.shareID ?? CostShare.otherID,
                title: title($0.category),
                color: ShareColor.category(index: $0.category.colorIndex),
                amount: $0.amount
            )
        }
        let summary = summary(of: spent, code: code, exchange: exchange)
        
        return ShareGroup(
            shares: shareCalculator.shares(slices, otherTitle: otherTitle),
            summary: CostSummary(amount: summary.expense, excludedCount: summary.excludedCount)
        )
    }
    
    // MARK: - Periods
    
    func entries(_ entries: [AssetEntry], in period: LedgerPeriod) -> [AssetEntry] {
        guard let interval = interval(of: period) else { return entries }
        return entries.filter { contains($0, in: interval) }
    }
    
    func interval(of period: LedgerPeriod) -> DateInterval? {
        switch period {
        case .month(let date): calendar.dateInterval(of: .month, for: date)
        case .year(let date): calendar.dateInterval(of: .year, for: date)
        case .all: nil
        }
    }
    
    func months(of entries: [AssetEntry], today: Date, keeping period: LedgerPeriod) -> [Date] {
        guard case .month(let month) = period else { return starts(of: entries, component: .month, including: [today]) }
        return starts(of: entries, component: .month, including: [today, month])
    }
    
    func years(of entries: [AssetEntry], today: Date, keeping period: LedgerPeriod) -> [Date] {
        guard case .year(let year) = period else { return starts(of: entries, component: .year, including: [today]) }
        return starts(of: entries, component: .year, including: [today, year])
    }
    
    func trailingYear(today: Date) -> DateInterval? {
        guard
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today)),
            let start = calendar.date(byAdding: .year, value: -1, to: tomorrow)
        else { return nil }
        
        return DateInterval(start: start, end: tomorrow)
    }
    
    func trend(of entries: [AssetEntry], value: Decimal?, code: String, today: Date, exchange: Exchange) -> LedgerTrend? {
        guard let window = trailingYear(today: today) else { return nil }
        
        let recent = entries.filter { contains($0, in: window) }
        guard let first = recent.map(\.day).min() else { return nil }
        
        let summary = summary(of: recent, code: code, exchange: exchange)
        
        guard !recent.contains(where: { $0.kind == .income }) else {
            guard let value, value > 0 else { return nil }
            
            return .yield(
                net: summary.net,
                ratio: (summary.net / value).double,
                excludedCount: summary.excludedCount
            )
        }
        
        return .ownership(
            monthly: summary.expense / Decimal(monthCount(from: first, to: today)),
            excludedCount: summary.excludedCount
        )
    }
    
    // MARK: - Entries
    
    func preferredKind(of entries: [AssetEntry], category: AssetCategory) -> AssetEntryKind {
        latest(of: entries)?.kind ?? AssetEntryKind.preferred(for: category)
    }
    
    func kindOrder(of entries: [AssetEntry], category: AssetCategory) -> [AssetEntryKind] {
        let preferred = preferredKind(of: entries, category: category)
        return [preferred] + AssetEntryKind.allCases.filter { $0 != preferred }
    }
    
    func categories(for category: AssetCategory, kind: AssetEntryKind, keeping current: AssetEntryCategory) -> [AssetEntryCategory] {
        let choices = AssetEntryCategory.choices(for: category, kind: kind)
        guard !choices.contains(current) else { return choices }
        return choices.dropLast() + [current, .other]
    }
    
    func defaultCategory(of kind: AssetEntryKind, for category: AssetCategory, in entries: [AssetEntry]) -> AssetEntryCategory {
        latest(of: entries.filter { $0.kind == kind })?.category
            ?? AssetEntryCategory.choices(for: category, kind: kind).first
            ?? .other
    }
    
    func template(for choice: LedgerChoice, in entries: [AssetEntry]) -> AssetEntry? {
        latest(of: entries.filter { $0.choice == choice })
    }
    
    func prefill(
        for choice: LedgerChoice,
        in entries: [AssetEntry],
        isAmountEmpty: Bool,
        currencyCode: String,
        isCurrencyChosen: Bool
    ) -> AssetEntry? {
        guard isAmountEmpty else { return nil }
        
        let candidates = isCurrencyChosen ? entries.filter { $0.currencyCode == currencyCode } : entries
        return template(for: choice, in: candidates)
    }
    
    func draft(
        for asset: Asset,
        kind: AssetEntryKind,
        entries: [AssetEntry],
        today: Date
    ) -> AssetEntry {
        let current = entries.filter { $0.assetCode == nil || $0.assetCode == asset.currencyCode }
        
        return AssetEntry(
            assetID: asset.id,
            kind: kind,
            category: defaultCategory(of: kind, for: asset.category, in: entries),
            amount: 0,
            currencyCode: latest(of: current)?.currencyCode ?? asset.currencyCode,
            day: calendar.startOfDay(for: today)
        )
    }
    
    func edited(_ draft: AssetEntry, amount: Decimal?, from initial: AssetEntry, assetCode: String, exchange: Exchange) -> AssetEntry {
        var edited = draft
        edited.note = draft.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount ?? 0
        edited.day = calendar.startOfDay(for: draft.day)
        
        let isRepriced = edited.amount != initial.amount
            || edited.currencyCode != initial.currencyCode
            || edited.assetCode != assetCode
            || edited.assetAmount == nil
        
        return isRepriced ? snapshot(of: edited, assetCode: assetCode, exchange: exchange) : edited
    }
    
    func repeated(_ entry: AssetEntry, now: Date, id: UUID = UUID()) -> AssetEntry {
        var copy = entry
        copy.id = id
        copy.day = calendar.startOfDay(for: now)
        copy.createdAt = now
        return copy
    }
    
    // MARK: - Helpers
    
    private func latest(of entries: [AssetEntry]) -> AssetEntry? {
        entries.max { $0.createdAt < $1.createdAt }
    }
    
    private func contains(_ entry: AssetEntry, in interval: DateInterval) -> Bool {
        entry.day >= interval.start && entry.day < interval.end
    }
    
    private func starts(of entries: [AssetEntry], component: Calendar.Component, including dates: [Date]) -> [Date] {
        Set((entries.map(\.day) + dates).compactMap { calendar.dateInterval(of: component, for: $0)?.start })
            .sorted(by: >)
    }
    
    private func monthCount(from first: Date, to today: Date) -> Int {
        let start = calendar.monthStart(of: first)
        let end = calendar.monthStart(of: today)
        guard let months = calendar.dateComponents([.month], from: start, to: end).month else { return 1 }
        
        return min(max(months + 1, 1), yearMonths)
    }
}
