//
//  BalanceStartViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceStartViewModel {
    var amount: AmountInput
    
    var isNegative = false {
        didSet {
            guard isNegative != oldValue else { return }
            haptics.play(.selection)
        }
    }
    
    var currencyCode: String {
        get { currency.baseCode }
        set { currency.choose(base: newValue) }
    }
    
    var canContinue: Bool {
        amount.value != nil
    }
    
    let title = L10n("Balance.question")
    let continueTitle = L10n("Balance.continue")
    let skipTitle = L10n("Balance.skip")
    let titles = CommonTitles()
    let changes = ChangeRunner()
    
    private let store = BalanceStore.shared
    private let settings = BalanceSettings.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let editor = BalanceEditor()
    
    init() {
        amount = AmountInput(nil)
    }
    
    func save() {
        guard let value = amount.value else { return }
        
        let record = BalanceRecord(amount: editor.signed(value, isNegative: isNegative), currencyCode: currency.baseCode, now: AppDependencies.now)
        guard changes.run(.success, { try store.save(record) }) else { return }
        settings.choose(true)
    }
    
    func skip() {
        settings.choose(false)
    }
}
