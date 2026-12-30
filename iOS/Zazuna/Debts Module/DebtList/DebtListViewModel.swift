//
//  DebtListViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DebtListViewModel {
    var openSides: [DebtSideViewModel] {
        sides.filter(\.isOpen)
    }
    
    var lockedItems: [DebtItem] {
        isFocused ? [] : store.lockedDebts.map { factory.item(for: $0, repaid: 0, today: today) }
    }
    
    var repaidItems: [DebtItem] {
        guard !isFocused else { return [] }
        
        let today = self.today
        let namesSide = hasBothSides || openSides.isEmpty
        let key: [AnyHashable] = [store.revision, today, LanguageManager.shared.locale]
        
        return repaidCache.value(for: key) {
            calculator
                .sortedByRepayment(store.repaidDebts) { store.payments(of: $0) }
                .map { factory.item(for: $0, today: today, namesSide: namesSide) }
        }
    }
    
    var shares: [[CostShare]] {
        sides.map(\.shares)
    }
    
    var hasDebts: Bool {
        DebtKind.allCases.contains { store.hasDebts($0) }
    }
    
    var lastAddedDebt: Debt? {
        store.lastAdded
    }
    
    var repaidTitle: String {
        L10n("Debts.repaid.section")
    }
    
    var emptyTitle: String {
        L10n("Debts.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Debts.Empty.message")
    }
    
    var addTitle: String {
        AssetsSegment.debts.addTitle
    }
    
    var payTitle: String {
        L10n("Debts.pay")
    }
    
    private var today = AppDependencies.now
    
    private var hasBothSides: Bool {
        DebtKind.allCases.allSatisfy { store.hasDebts($0) }
    }
    
    private var isFocused: Bool {
        sides.contains(where: \.isFocused)
    }
    
    let sides = DebtKind.allCases.map { DebtSideViewModel(kind: $0) }
    let actions = DebtActions()
    let router = AppRouter.shared
    let titles = CommonTitles()
    
    private let store = DebtStore.shared
    private let factory = DebtItemFactory()
    private let calculator = DebtCalculator()
    private let repaidCache = KeyedCache<[DebtItem]>()
    
    func clearFocus() {
        sides.forEach { $0.focus.clear() }
    }
    
    func keepFocus() {
        sides.forEach { $0.keepFocus() }
    }
    
    func refreshToday() {
        today = AppDependencies.now
        sides.forEach { $0.refreshToday() }
    }
    
    func revealLastAdded() {
        sides.forEach { $0.revealLastAdded() }
    }
}
