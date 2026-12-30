//
//  BalanceSettings.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class BalanceSettings {
    @ObservationIgnored var onChange: (() -> Void)?
    
    var isOn: Bool {
        choice == .on
    }
    
    private(set) var choice: BalanceChoice
    private(set) var isAsking = false
    
    private let defaults: UserDefaults
    private let key = AppStorageKey.balance.key
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        choice = BalanceChoice(stored: defaults.object(forKey: AppStorageKey.balance.key) as? Bool)
    }
    
    func choose(_ isOn: Bool) {
        store(isOn)
        isAsking = false
        onChange?()
    }
    
    func ask(isNewAccount: Bool, hasServerSettings: Bool, hasRecords: Bool) {
        isAsking = choice == .unanswered && isNewAccount && hasServerSettings && !hasRecords
    }
    
    func reset() {
        choice = BalanceChoice(stored: defaults.object(forKey: key) as? Bool)
        isAsking = false
    }
    
    private func store(_ value: Bool) {
        defaults.set(value, forKey: key)
        choice = BalanceChoice(stored: value)
    }
}

// MARK: - Shared
extension BalanceSettings {
    static var shared: BalanceSettings {
        AppDependencies.scoped?.balanceSettings ?? live
    }
    
    private static let live = BalanceSettings()
}

// MARK: - Sync
extension BalanceSettings: SyncSettings {
    var syncFields: [String: SyncValue] {
        choice.isAnswered ? [SyncSettingsField.balance: .bool(isOn)] : [:]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        guard let value = fields[SyncSettingsField.balance]?.bool else { return }
        store(value)
        isAsking = false
    }
}
