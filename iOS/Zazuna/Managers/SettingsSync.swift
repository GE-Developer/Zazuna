//
//  SettingsSync.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class SettingsSync: SyncSettings {
    var syncFields: [String: SyncValue] {
        parts.reduce(into: [:]) { fields, part in
            fields.merge(part.syncFields) { current, _ in current }
        }
    }
    
    static let shared = SettingsSync(parts: [CurrencyManager.shared, ProfileManager.shared, PreferenceSync.shared, BalanceSettings.shared])
    
    private let parts: [any SyncSettings]
    
    init(parts: [any SyncSettings]) {
        self.parts = parts
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        parts.forEach { $0.applySync(fields) }
    }
}
