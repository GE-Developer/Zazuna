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
    @ObservationIgnored var onChange: ((Set<String>) -> Void)?
    
    private(set) var name: String?
    
    private var userID: UUID?
    
    private let defaults: UserDefaults
    private let nameKey = AppStorageKey.profileName.key
    private let termsKey = AppStorageKey.termsAcceptedAt.key
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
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
    
    func acceptTerms() {
        guard defaults.string(forKey: termsKey) == nil else { return }
        defaults.set(AppDependencies.now.ISO8601Format(), forKey: termsKey)
        onChange?([SyncSettingsField.termsAcceptedAt])
    }
    
    func applyName(given: String?, family: String?) {
        let value = [given, family]
            .compactMap { part in part.map { AuthValidator.normalizedName($0) } }
            .first { !$0.isEmpty }
        guard let value, name == nil else { return }
        store(value)
        onChange?([SyncSettingsField.nameDefault])
    }
    
    func rename(_ text: String) {
        let value = AuthValidator.normalizedName(text)
        let newName = value.isEmpty ? nil : value
        guard newName != name else { return }
        store(newName)
        onChange?([SyncSettingsField.name])
    }
    
    private func store(_ value: String?) {
        name = value
        defaults.set(value, forKey: nameKey)
    }
}

// MARK: - Sync
extension ProfileManager: SyncSettings {
    var syncFields: [String: SyncValue] {
        let name = name.map { SyncValue.string($0) } ?? .null
        return [
            SyncSettingsField.name: name,
            SyncSettingsField.nameDefault: name,
            SyncSettingsField.termsAcceptedAt: defaults.string(forKey: termsKey).map { SyncValue.string($0) } ?? .null
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        if let value = fields[SyncSettingsField.name] {
            let text = value.string.map { AuthValidator.normalizedName($0) }
            store(text?.isEmpty == false ? text : nil)
        }
        
        if let value = fields[SyncSettingsField.termsAcceptedAt]?.string {
            defaults.set(value, forKey: termsKey)
        }
    }
}

// MARK: - Shared
extension ProfileManager {
    static var shared: ProfileManager {
        AppDependencies.scoped?.profile ?? live
    }
    
    private static let live = ProfileManager()
}
