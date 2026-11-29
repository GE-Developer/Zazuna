//
//  ShareFocus.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ShareFocus {
    var id: String?
    var currencyCode: String?
    
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    
    func share(in shares: [CostShare]) -> CostShare? {
        ShareGroup(shares: shares).share(id: id)
    }
    
    func toggle(_ share: CostShare) {
        id = id == share.id ? nil : share.id
        haptics.selectionChanged()
    }
    
    func clear() {
        id = nil
    }
    
    func keep(in shares: [CostShare]) {
        guard id != nil, share(in: shares) == nil else { return }
        id = nil
    }
    
    func reveal(_ categoryID: String?, in group: ShareGroup) {
        guard let share = share(in: group.shares), !group.contains(categoryID, in: share) else { return }
        id = nil
    }
    
    func percent(of share: CostShare) -> String {
        Formatters.current.percent.string(for: share)
    }
    
    func value(of share: CostShare) -> String {
        let amount = Formatters.current.money.roundedStrings(share.amount, code: currencyCode ?? currency.baseCode).full
        return "\(amount), \(percent(of: share))"
    }
    
    func hint(for share: CostShare) -> String {
        share.id == id ? L10n("Chart.hint.selected") : L10n("Chart.hint")
    }
    
    func announcement(in shares: [CostShare]) -> String {
        share(in: shares).map { String(format: L10n("Chart.focused"), $0.title) } ?? L10n("Chart.unfocused")
    }
    
    func amountLabel(_ title: String, in shares: [CostShare]) -> String {
        share(in: shares).map { "\($0.title), \(title)" } ?? title
    }
}
