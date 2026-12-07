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
            SyncSettingsField.name: name.map(SyncValue.string) ?? .null,
            SyncSettingsField.entryCurrency: entryCurrency.map(SyncValue.string) ?? .null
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
    let email: String?
    let categories: [String: SyncValue]
    let baseCurrency: String?
    let entryCurrency: String?
    let data: [String: SyncValue]
    let epoch: Int64
    let updatedAt: String
    
    enum CodingKeys: String, CodingKey {
        case name, email, categories, data, epoch
        case baseCurrency = "base_currency"
        case entryCurrency = "entry_currency"
        case updatedAt = "updated_at"
    }
}
