//
//  ShareListFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ShareListFactory {
    let locale: Locale
    let strings: (Decimal) -> MoneyStrings
    
    private let calculator = ShareCalculator()
    private let restID = "rest"
    private let fullCount = 4
    private let shortCount = 3
    
    func item(for lines: [ShareLine], isIncome: Bool = false) -> ShareListItem? {
        let paid = lines.filter { $0.amount > 0 }
        guard !paid.isEmpty else { return nil }
        
        let shares = calculator.shares(inOrder: calculator.sorted(paid.map { slice(of: $0) }))
        let shownCount = shares.count > fullCount ? shortCount : shares.count
        let rest = rest(of: Array(shares.dropFirst(shownCount)))
        let linesByID = Dictionary(paid.map { ($0.id, $0) }) { first, _ in first }
        let titles = Dictionary(grouping: paid) { $0.title }
        
        return ShareListItem(
            rows: shares.compactMap { share in
                linesByID[share.id].map { row(of: $0, share: share, namesKind: titles[$0.title, default: []].count > 1, isIncome: isIncome) }
            },
            shownCount: shownCount,
            shares: shares.prefix(shownCount) + [rest].compactMap(\.self),
            allShares: shares,
            rest: rest.map { restItem(of: $0) }
        )
    }
    
    private func slice(of line: ShareLine) -> ShareCalculator.Slice {
        (id: line.id, title: line.title, color: .category(index: line.category?.colorIndex), amount: line.amount)
    }
    
    private func rest(of shares: [CostShare]) -> CostShare? {
        guard !shares.isEmpty else { return nil }
        
        return CostShare(
            id: restID,
            title: L10n("\(shares.count) Assistant.moreCategories"),
            color: .category(index: nil),
            amount: shares.reduce(0) { $0 + $1.amount },
            fraction: shares.reduce(0) { $0 + $1.fraction },
            percent: shares.reduce(0) { $0 + $1.percent }
        )
    }
    
    // MARK: - Rows
    
    private func row(of line: ShareLine, share: CostShare, namesKind: Bool, isIncome: Bool) -> ShareRowItem {
        let details = [namesKind ? line.kind?.pluralTitle : nil, percent(of: share)].compactMap(\.self)
        let amount = strings(line.amount)
        
        return ShareRowItem(
            id: line.id,
            title: line.title,
            detail: details.joined(separator: "\n"),
            category: line.category,
            color: share.color,
            amount: amount,
            isIncome: isIncome,
            route: line.route,
            label: ([line.title] + details + [amount.spokenText]).joined(separator: ", ")
        )
    }
    
    private func restItem(of share: CostShare) -> ShareRestItem {
        let percent = percent(of: share)
        let amount = strings(share.amount)
        return ShareRestItem(title: share.title, percent: percent, amount: amount, label: [share.title, percent, amount.spokenText].joined(separator: ", "))
    }
    
    private func percent(of share: CostShare) -> String {
        PercentFormatter(locale: locale).string(for: share)
    }
}
