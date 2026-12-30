//
//  FakeSettings.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class FakeSettings: SyncSettings {
    var base = "USD"
    var entry: String?
    var name: String?
    var theme = "system"
    
    var syncFields: [String: SyncValue] {
        [
            SyncSettingsField.baseCurrency: .string(base),
            SyncSettingsField.entryCurrency: entry.map(SyncValue.string) ?? .null,
            SyncSettingsField.name: name.map(SyncValue.string) ?? .null,
            SyncSettingsField.nameDefault: name.map(SyncValue.string) ?? .null,
            "data.theme": .string(theme)
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        if let code = fields[SyncSettingsField.baseCurrency]?.string { base = code }
        if let value = fields[SyncSettingsField.entryCurrency] { entry = value.string }
        if let value = fields[SyncSettingsField.name] { name = value.string }
        if let value = fields["data.theme"]?.string { theme = value }
    }
}
