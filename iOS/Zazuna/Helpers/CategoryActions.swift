//
//  CategoryActions.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CategoryActions {
    let changes: ChangeRunner
    
    private let store = CategoryStore.shared
    private let records = CategoryRecords()
    private let rule = CategoryNameRule()
    
    init(changes: ChangeRunner = ChangeRunner()) {
        self.changes = changes
    }
    
    func add(name: String, kind: CategoryKind) -> UUID? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rule.isValid(name, kind: kind, among: store.categories, editing: nil) else { return nil }
        
        var id: UUID?
        changes.run {
            id = try store.add(name: name, kind: kind)
            records.refresh()
        }
        return id
    }
    
    @discardableResult
    func rename(_ category: PaymentCategory, to name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard rule.isValid(name, kind: category.kind, among: store.categories, editing: category.id) else { return false }
        
        var renamed = category
        renamed.customName = name
        return changes.run {
            try store.save(renamed)
            records.refresh()
        }
    }
}
