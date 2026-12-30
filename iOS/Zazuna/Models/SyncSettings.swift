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

extension SyncKey {
    static let settings = SyncKey(type: "settings", id: .stable("settings"))
}
