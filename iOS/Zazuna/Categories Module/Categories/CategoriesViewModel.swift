//
//  CategoriesViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CategoriesViewModel {
    var name = ""
    var isShowingEditor = false
    
    var categories: [PaymentCategory] {
        store.categories(of: kind)
    }
    
    var editorTitle: String {
        editedCategory == nil ? L10n("Categories.Editor.add") : renameTitle
    }
    
    var canSave: Bool {
        guard !trimmedName.isEmpty, !isSame(trimmedName, as: L10n("Payments.Section.noCategory")) else { return false }
        
        return !store.categories(of: kind).contains {
            $0.id != editedCategory?.id
            && isSame($0.title, as: trimmedName)
        }
    }
    
    var title: String {
        L10n("PaymentForm.categories")
    }
    
    var kindTitle: String {
        kind.pluralTitle
    }
    
    var closeTitle: String {
        L10n("Settings.close")
    }
    
    var renameTitle: String {
        L10n("Categories.Editor.rename")
    }
    
    var editorMessage: String {
        L10n("Categories.Editor.message")
    }
    
    var namePlaceholder: String {
        L10n("Categories.Editor.name")
    }
    
    var addTitle: String {
        L10n("Categories.Editor.add")
    }
    
    var saveTitle: String {
        editedCategory == nil ? L10n("Payments.Action.add") : L10n("PaymentForm.save")
    }
    
    var cancelTitle: String {
        L10n("Payments.Action.cancel")
    }
    
    var emptyTitle: String {
        L10n("Categories.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Categories.Empty.message")
    }
    
    private(set) var didCreate = false
    
    private var editedCategory: PaymentCategory?
    
    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    let changes = ChangeRunner()
    let deletion = DeleteRequest<PaymentCategory>()
    let kind: CategoryKind
    
    private let store = CategoryStore.shared
    private let records = CategoryRecords()
    private let onCreate: (UUID) -> Void
    
    init(kind: CategoryKind, onCreate: @escaping (UUID) -> Void) {
        self.kind = kind
        self.onCreate = onCreate
    }
    
    func add() {
        openEditor(for: nil)
    }
    
    func rename(_ category: PaymentCategory) {
        openEditor(for: category)
    }
    
    func save() {
        guard canSave else { return }
        
        changes.run {
            if var category = editedCategory {
                category.customName = trimmedName
                try store.save(category)
            } else {
                onCreate(try store.add(name: trimmedName, kind: kind))
                didCreate = true
            }
            
            records.refresh()
        }
    }
    
    func deleteMessage(for category: PaymentCategory) -> String {
        let key: String.LocalizationValue = switch category.kind {
        case .subscription: "Categories.Delete.subscription"
        case .expense: "Categories.Delete.expense"
        case .spending: "Categories.Delete.spending"
        case .income: "Categories.Delete.income"
        }
        return String(format: L10n(key), category.title)
    }
    
    func requestDelete(_ category: PaymentCategory) {
        deletion.request(category)
    }
    
    func delete(_ category: PaymentCategory) {
        changes.run {
            try store.delete(category)
            records.refresh()
        }
    }
    
    func move(from offsets: IndexSet, to destination: Int) {
        changes.run { try store.reorder(categories.map(\.id).moved(from: offsets, to: destination)) }
    }
    
    private func isSame(_ first: String, as second: String) -> Bool {
        first.localizedCaseInsensitiveCompare(second) == .orderedSame
    }
    
    private func openEditor(for category: PaymentCategory?) {
        editedCategory = category
        name = category?.title ?? ""
        isShowingEditor = true
    }
}
