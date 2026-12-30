//
//  CategoriesViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CategoriesViewModel: DeletionActions {
    var name = ""
    var isShowingEditor = false
    
    var categories: [PaymentCategory] {
        store.categories(of: kind).filter { !deletingIDs.contains($0.id) }
    }
    
    var editorTitle: String {
        editedCategory == nil ? addTitle : renameTitle
    }
    
    var canSave: Bool {
        rule.isValid(name, kind: kind, among: store.categories, editing: editedCategory?.id)
    }
    
    var changes: ChangeRunner {
        actions.changes
    }
    
    var title: String {
        L10n("PaymentForm.categories")
    }
    
    var kindTitle: String {
        kind.pluralTitle
    }
    
    var renameTitle: String {
        L10n("Categories.Editor.rename")
    }
    
    var editorMessage: String {
        L10n("Categories.Editor.message")
    }
    
    var addTitle: String {
        L10n("Categories.Editor.add")
    }
    
    var saveTitle: String {
        editedCategory == nil ? titles.add : titles.save
    }
    
    var emptyTitle: String {
        L10n("Categories.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Categories.Empty.message")
    }
    
    private(set) var didCreate = false
    
    private var editedCategory: PaymentCategory?
    private var deletingIDs: Set<UUID> = []
    
    let deletion = DeleteRequest<PaymentCategory>()
    let moveSettler = MoveSettler()
    let titles = CommonTitles()
    let kind: CategoryKind
    
    private let store = CategoryStore.shared
    private let records = CategoryRecords()
    private let actions = CategoryActions()
    private let rule = CategoryNameRule()
    private let haptics = HapticsManager.shared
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
        if let category = editedCategory {
            actions.rename(category, to: name)
        } else if let id = actions.add(name: name, kind: kind) {
            onCreate(id)
            didCreate = true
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
    
    @discardableResult
    func delete(_ category: PaymentCategory) -> Bool {
        deletingIDs.insert(category.id)
        haptics.play(.light)
        
        Task {
            await changes.run(nil) {
                try await store.delete(category)
                records.refresh()
            }
            deletingIDs.remove(category.id)
        }
        return true
    }
    
    func move(from offsets: IndexSet, to destination: Int) {
        changes.run { try store.reorder(categories.map(\.id).moved(from: offsets, to: destination)) }
        moveSettler.moved()
    }
    
    private func openEditor(for category: PaymentCategory?) {
        editedCategory = category
        name = category?.title ?? ""
        isShowingEditor = true
    }
}
