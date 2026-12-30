//
//  BalanceFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceFormViewModel {
    var amount: AmountInput
    var currencyCode: String
    
    var isNegative: Bool {
        get { isMinus }
        set {
            guard newValue != isMinus else { return }
            isMinus = newValue
            haptics.play(.selection)
        }
    }
    
    var title: String {
        draft.isStart ? L10n("Balance.start") : L10n("Balance.adjustment")
    }
    
    var subtitle: String? {
        draft.record.map { factory.dateText(of: $0, today: AppDependencies.now) }
    }
    
    var isNew: Bool {
        draft.record == nil
    }
    
    var canSave: Bool {
        amount.value != nil && hasRate
    }
    
    var hasChanges: Bool {
        amount.hasChanges || isNegative != initialNegative || currencyCode != draft.currencyCode
    }
    
    var hint: String? {
        guard hasRate else { return L10n("Assets.noRate") }
        return hints.amount ?? difference.map { factory.differenceText($0, baseCode: currency.baseCode, isApproximate: draft.isApproximate) }
    }
    
    var isDeleted: Bool {
        !isNew && store.record(id: draft.id) == nil
    }
    
    var deleteTitle: String {
        draft.isStart ? L10n("Balance.start.delete") : L10n("Balance.adjustment.delete")
    }
    
    var balance: BalanceState? {
        service.current
    }
    
    private var draft: BalanceDraft
    private var isMinus: Bool
    
    private var initialNegative: Bool {
        (draft.amount ?? 0) < 0
    }
    
    private var hasRate: Bool {
        currencyCode == currency.baseCode || currency.convertToBase(1, from: currencyCode) != nil
    }
    
    private var difference: Decimal? {
        editor.difference(of: draft, amount: amount.value, isNegative: isNegative, currencyCode: currencyCode, baseCode: currency.baseCode, convert: currency.conversion)
    }
    
    let actions = BalanceActions()
    let titles = CommonTitles()
    
    private let hints: AIMarkHints
    private let isPrefill: Bool
    private let store = BalanceStore.shared
    private let service = BalanceService.shared
    private let currency = CurrencyManager.shared
    private let haptics = HapticsManager.shared
    private let factory = BalanceItemFactory()
    private let editor = BalanceEditor()
    
    init(draft: BalanceDraft, marks: Set<AIField> = []) {
        self.draft = draft
        hints = AIMarkHints(marks: marks)
        amount = AmountInput(draft.amount.map { $0.magnitude })
        isMinus = (draft.amount ?? 0) < 0
        currencyCode = draft.currencyCode
        isPrefill = BalanceEditor().isPrefill(draft)
    }
    
    func requestDelete() {
        guard let record = draft.record else { return }
        actions.requestDelete(record)
    }
    
    @discardableResult
    func refreshPrefill() -> Bool {
        let latest = service.newDraft()
        
        guard let fresh = editor.refreshed(draft, with: latest, isUntouched: isPrefill && !hasChanges) else {
            draft = editor.recomputed(draft, with: latest)
            return false
        }
        
        prefill(fresh)
        return true
    }
    
    func save() -> Bool {
        guard canSave, let value = amount.value else { return false }
        
        if refreshPrefill() {
            return false
        }
        
        return actions.save(editor.record(from: draft, amount: value, isNegative: isNegative, currencyCode: currencyCode, now: AppDependencies.now))
    }
    
    private func prefill(_ fresh: BalanceDraft) {
        draft = fresh
        amount = AmountInput(fresh.amount.map { $0.magnitude })
        isMinus = initialNegative
        currencyCode = fresh.currencyCode
    }
}
