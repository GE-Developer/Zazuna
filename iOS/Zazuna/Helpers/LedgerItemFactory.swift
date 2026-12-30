//
//  LedgerItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct LedgerItemFactory {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var dates: SpendDateFormatter {
        Formatters.current.dates
    }
    
    private let currency = CurrencyManager.shared
    private let calculator = AssetLedgerCalculator()
    
    func item(for entry: AssetEntry, asset: Asset) -> LedgerItem {
        let categoryTitle = entry.category.title
        let note = entry.note.singleLine
        let title = note.isEmpty ? categoryTitle : note
        let subtitle = note.isEmpty ? nil : categoryTitle
        let convertedText = convertedText(for: entry, asset: asset)
        let spoken = spokenAmount(entry.amount, kind: entry.kind, code: entry.currencyCode)
        
        return LedgerItem(
            subtitle: subtitle,
            accessibilityLabel: [title, subtitle, spoken, convertedText].compactMap(\.self).joined(separator: ", "),
            entry: entry,
            color: color(of: entry.category, kind: entry.kind),
            title: title,
            amount: signed(entry.kind.sign * entry.amount, code: entry.currencyCode),
            convertedText: convertedText
        )
    }
    
    func groups(of entries: [AssetEntry], asset: Asset, byMonth: Bool, today: Date) -> [TotalGroup<LedgerItem>] {
        let calendar = Calendar.zazuna
        let groups = Dictionary(grouping: entries) { entry in
            byMonth ? calendar.monthStart(of: entry.day) : entry.day
        }
        
        return groups.keys.sorted(by: >).map { start in
            let entries = groups[start] ?? []
            let summary = calculator.summary(of: entries, code: asset.currencyCode, exchange: currency.exchange)
            
            return TotalGroup(
                id: (byMonth ? "month-" : "day-") + calendar.dayString(from: start),
                title: byMonth ? dates.monthTitle(start, today: today) : dates.dayTitle(start, today: today),
                total: total(of: summary, code: asset.currencyCode),
                items: entries.map { item(for: $0, asset: asset) }
            )
        }
    }
    
    func line(for asset: Asset, entries: [AssetEntry], today: Date) -> LedgerLine? {
        let monthEntries = calculator.entries(entries, in: .month(today))
        guard !monthEntries.isEmpty else { return nil }
        
        let summary = calculator.summary(of: monthEntries, code: asset.currencyCode, exchange: currency.exchange)
        let period = String(format: L10n("Ledger.row.period"), dates.monthName(today, today: today))
        let spoken = String(format: L10n("Ledger.row.a11y"), period, spokenNet(summary.net, code: asset.currencyCode))
        let excluded = CostSummary.excludedText(count: summary.excludedCount)
        
        return LedgerLine(
            amount: total(of: summary, code: asset.currencyCode),
            period: period,
            isIncome: summary.net > 0,
            accessibilityLabel: [spoken, excluded].compactMap(\.self).joined(separator: ", ")
        )
    }
    
    func total(of summary: LedgerSummary, code: String) -> MoneyStrings {
        money.approximateStrings(signed(summary.net, code: code), if: summary.excludedCount > 0)
    }
    
    func signed(_ amount: Decimal, code: String) -> MoneyStrings {
        money.signedStrings(amount, code: code)
    }
    
    func color(of category: AssetEntryCategory, kind: AssetEntryKind) -> ShareColor {
        kind == .income ? .income : .category(index: category.colorIndex)
    }
    
    func spokenAmount(_ amount: Decimal, kind: AssetEntryKind, code: String) -> String {
        let text = money.trimmedStrings(amount, code: code).full
        return String(format: kind == .income ? L10n("Ledger.a11y.income") : L10n("Ledger.a11y.expense"), text)
    }
    
    func spokenNet(_ net: Decimal, code: String) -> String {
        let text = money.trimmedStrings(abs(net), code: code).full
        
        switch net {
        case ..<0: return String(format: L10n("Ledger.a11y.loss"), text)
        case 0: return text
        default: return String(format: L10n("Ledger.a11y.profit"), text)
        }
    }
    
    private func convertedText(for entry: AssetEntry, asset: Asset) -> String? {
        guard entry.currencyCode != asset.currencyCode else { return nil }
        
        let amount = calculator.amount(of: entry, in: asset.currencyCode, exchange: currency.exchange)
        return money.convertedText(amount, code: asset.currencyCode)
    }
}
