//
//  CategoryNameRule.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CategoryNameRule {
    func isValid(_ name: String, kind: CategoryKind, among categories: [PaymentCategory], editing: UUID?) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !isSame(name, as: PaymentCategory.noCategoryTitle) else { return false }
        
        return !categories.contains { $0.kind == kind && $0.id != editing && isSame($0.title, as: name) }
    }
    
    private func isSame(_ first: String, as second: String) -> Bool {
        first.localizedCaseInsensitiveCompare(second) == .orderedSame
    }
}
