//
//  SyncSettings.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
protocol SyncSettings: AnyObject {
    var syncFields: [String: SyncValue] { get }
    
    func applySync(_ fields: [String: SyncValue])
}

enum SyncSettingsField {
    static let name = "name"
    static let nameDefault = "name_default"
    static let baseCurrency = "base_currency"
    static let entryCurrency = "entry_currency"
    static let data = "data"
    static let categories = "categories"
    static let dataPrefix = "data."
    static let categoriesPrefix = "categories."
    static let termsAcceptedAt = "data.terms_accepted_at"
    static let rejectedAll = "*"
}

extension SyncKey {
    static let settings = SyncKey(type: "settings", id: .stable("settings"))
}
