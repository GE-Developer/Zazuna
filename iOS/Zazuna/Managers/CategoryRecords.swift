//
//  CategoryRecords.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CategoryRecords {
    private let journals: [SpendStore]
    private let plans: IncomePlanStore
    
    init(journals: [SpendStore] = JournalKind.allCases.map { SpendStore.store(for: $0) }, plans: IncomePlanStore = .shared) {
        self.journals = journals
        self.plans = plans
    }
    
    func refresh() {
        journals.forEach { $0.refresh() }
        plans.refresh()
    }
}
