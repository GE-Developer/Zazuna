//
//  SyncSettingsRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct SyncSettingsRow: Codable, Hashable, Sendable {
    var fields: [String: SyncValue] {
        var fields: [String: SyncValue] = [
            SyncSettingsField.name: name.map { SyncValue.string($0) } ?? .null,
            SyncSettingsField.entryCurrency: entryCurrency.map { SyncValue.string($0) } ?? .null
        ]
        
        if let baseCurrency {
            fields[SyncSettingsField.baseCurrency] = .string(baseCurrency)
        }
        
        for (key, value) in data {
            fields[SyncSettingsField.dataPrefix + key] = value
        }
        
        return fields
    }
    
    let name: String?
    let categories: [String: SyncValue]
    let baseCurrency: String?
    let entryCurrency: String?
    let data: [String: SyncValue]
    let updatedAt: String
    
    enum CodingKeys: String, CodingKey {
        case name, categories, data
        case baseCurrency = "base_currency"
        case entryCurrency = "entry_currency"
        case updatedAt = "updated_at"
    }
}
