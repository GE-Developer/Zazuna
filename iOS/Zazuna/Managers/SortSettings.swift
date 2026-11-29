//
//  SortSettings.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SortSettings {
    var sort: PaymentSort {
        didSet { defaults.set(sort.rawValue, forKey: sortKey) }
    }
    
    var isGrouped: Bool {
        didSet { defaults.set(isGrouped, forKey: groupKey) }
    }
    
    static let shared = SortSettings()
    
    private let defaults = UserDefaults.standard
    private let sortKey = AppStorageKey.paymentSort.key
    private let groupKey = AppStorageKey.isGroupedByCategory.key
    
    private init() {
        sort = PaymentSort(rawValue: defaults.string(forKey: sortKey) ?? "") ?? .dueDate
        isGrouped = defaults.bool(forKey: groupKey)
    }
}
