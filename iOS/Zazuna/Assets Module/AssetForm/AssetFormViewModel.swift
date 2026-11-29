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
    
    var previewItem: AssetItem {
        factory.item(for: editedAsset)
    }
    
    var canSave: Bool {
        !editedAsset.name.isEmpty && editedAsset.amount > 0
    }
    
    var nameHint: String? {
        editedAsset.name.isEmpty ? L10n("AssetForm.name.hint") : nil
    }
    
    var amountHint: String? {
        editedAsset.amount > 0 ? nil : L10n("AssetForm.value.hint")
    }
    
    var unnamedTitle: String {
        L10n("AssetForm.unnamed")
    }
    
    var iconTitle: String {
        L10n("PaymentForm.icon")
    }
    
    var amountTitle: String {
        L10n("AssetForm.value")
    }
    
    var deleteTitle: String {
        L10n("AssetForm.delete")
    }
    
    private var canAdd: Bool {
        !isNew || PremiumRules.canAddAsset(to: store.assets.count, isPremium: purchases.isPremium)
    }
    
    private var editedAsset: Asset {
        var edited = asset
        edited.name = asset.name.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.note = asset.note.trimmingCharacters(in: .whitespacesAndNewlines)
        edited.amount = amount.value ?? 0
        return edited
    }
    
    let actions = AssetActions()
    let titles = FormTitles()
    let isNew: Bool
    
    private let initialAsset: Asset
    private let store = AssetStore.shared
    private let purchases = PurchaseManager.shared
    private let haptics = HapticsManager.shared
    private let factory = AssetItemFactory()
    
    init(asset: Asset) {
        self.asset = asset
        initialAsset = asset
        isNew = store.asset(id: asset.id) == nil
        amount = AmountInput(isNew ? nil : asset.amount)
    }
    
    func selectionChanged() {
        haptics.selectionChanged()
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
