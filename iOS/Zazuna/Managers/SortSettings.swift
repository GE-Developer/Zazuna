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
    
    private let defaults: UserDefaults
    private let sortKey = AppStorageKey.paymentSort.key
    private let groupKey = AppStorageKey.isGroupedByCategory.key
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        sort = PaymentSort(rawValue: defaults.string(forKey: sortKey) ?? "") ?? .dueDate
        isGrouped = defaults.bool(forKey: groupKey)
    }
}

// MARK: - Shared
extension SortSettings {
    static var shared: SortSettings {
        AppDependencies.scoped?.sorting ?? live
    }
    
    private static let live = SortSettings()
}
