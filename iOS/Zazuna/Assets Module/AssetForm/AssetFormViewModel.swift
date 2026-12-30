//
//  AssetFormViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AssetFormViewModel {
    var asset: Asset
    var amount: AmountInput
    var paywall: PaywallReason?
    
    var category: AssetCategory {
        get { asset.category }
        set { change(category: newValue) }
    }
    
    var iconChoices: [AssetIcon] {
        let icons = asset.category.icons
        return icons.contains(asset.icon) ? icons : icons + [asset.icon]
    }
    
    var title: String {
        isNew ? L10n("AssetForm.add") : L10n("AssetForm.edit")
    }
    
    var hasChanges: Bool {
        asset != initialAsset || amount.hasChanges
    }
    
    var isDeleted: Bool {
        !isNew && store.asset(id: asset.id) == nil
    }
    
    var canSave: Bool {
        !editedAsset.name.isEmpty
    }
    
    var mainHint: String? {
        hints.name ?? hints.category
    }
    
    var amountTitle: String {
        L10n("AssetForm.value")
    }
    
    var deleteTitle: String {
        L10n("AssetForm.delete")
    }
    
    private var canAdd: Bool {
        !isNew || store.canAdd
    }
    
    private var editedAsset: Asset {
        var edited = asset
        edited.name = asset.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.note = asset.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value
        return edited
    }
    
    let actions = AssetActions()
    let titles = CommonTitles()
    let isNew: Bool
    let hints: AIMarkHints
    
    private let initialAsset: Asset
    private let store = AssetStore.shared
    private let haptics = HapticsManager.shared
    
    init(asset: Asset, marks: Set<AIField> = []) {
        self.asset = asset
        hints = AIMarkHints(marks: marks)
        initialAsset = asset
        isNew = store.asset(id: asset.id) == nil
        amount = AmountInput(asset.amount)
    }
    
    func selectionChanged() {
        haptics.play(.selection)
    }
    
    func requestDelete() {
        actions.requestDelete(initialAsset)
    }
    
    func save() -> Bool {
        guard canSave else { return false }
        
        guard canAdd else {
            paywall = .assetLimit
            return false
        }
        
        return actions.save(editedAsset)
    }
    
    private func change(category: AssetCategory) {
        guard category != asset.category else { return }
        
        asset.category = category
        
        if category == initialAsset.category {
            asset.customIcon = initialAsset.customIcon
        } else if let icon = asset.customIcon, !category.icons.contains(icon) {
            asset.customIcon = nil
        }
    }
}
