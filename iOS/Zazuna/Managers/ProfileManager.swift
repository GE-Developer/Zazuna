//
//  ProfileManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ProfileManager {
    private(set) var name: String?
    
    private var userID: UUID?
    
    static let shared = ProfileManager()
    
    private let defaults = UserDefaults.standard
    private let nameKey = AppStorageKey.profileName.key
    private let termsKey = AppStorageKey.termsAcceptedAt.key
    
    private init() {
        name = defaults.string(forKey: nameKey)
    }
    
    func activate(userID: UUID) {
        guard self.userID != userID else { return }
        self.userID = userID
        name = defaults.string(forKey: nameKey)
    }
    
    func reset() {
        userID = nil
        name = nil
    }
    
    func acceptTerms(at date: Date = .now) {
        guard defaults.string(forKey: termsKey) == nil else { return }
        defaults.set(date.ISO8601Format(), forKey: termsKey)
        SyncManager.shared.settingsChanged([SyncSettingsField.termsAcceptedAt])
    }
    
    func applyName(given: String?, family: String?) {
        let value = [given, family]
            .compactMap { $0.map(AuthValidator.normalizedName) }
            .first { !$0.isEmpty }
        guard let value, name == nil else { return }
        store(value)
        SyncManager.shared.settingsChanged([SyncSettingsField.nameDefault])
    }
    
    func rename(_ text: String) {
        let value = AuthValidator.normalizedName(text)
        let newName = value.isEmpty ? nil : value
        guard newName != name else { return }
        store(newName)
        SyncManager.shared.settingsChanged([SyncSettingsField.name])
    }
    
    private func store(_ value: String?) {
        name = value
        defaults.set(value, forKey: nameKey)
    }
}

// MARK: - Sync
extension ProfileManager: SyncSettings {
    var syncFields: [String: SyncValue] {
        let name = name.map(SyncValue.string) ?? .null
        return [
            SyncSettingsField.name: name,
            SyncSettingsField.nameDefault: name,
            SyncSettingsField.termsAcceptedAt: defaults.string(forKey: termsKey).map(SyncValue.string) ?? .null
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        if let value = fields[SyncSettingsField.name] {
            let text = value.string.map(AuthValidator.normalizedName)
            store(text?.isEmpty == false ? text : nil)
        }
        
        if let value = fields[SyncSettingsField.termsAcceptedAt]?.string {
            defaults.set(value, forKey: termsKey)
        }
    }
}
