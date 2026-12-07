//
//  AppleNameStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AppleNameStore {
    private let key = AppStorageKey.pendingAppleNames.key
    private let defaults: UserDefaults
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }
    
    func save(_ name: PersonName, for appleUserID: String) {
        guard !name.isEmpty else { return }
        var names = all()
        names[appleUserID] = name
        store(names)
    }
    
    func remove(for appleUserID: String) {
        var names = all()
        guard names.removeValue(forKey: appleUserID) != nil else { return }
        store(names)
    }
    
    func removeAll() {
        defaults.removeObject(forKey: key)
    }
    
    func name(for appleUserID: String) -> PersonName? {
        all()[appleUserID]
    }
    
    private func all() -> [String: PersonName] {
        guard let data = defaults.data(forKey: key) else { return [:] }
        return (try? JSONDecoder().decode([String: PersonName].self, from: data)) ?? [:]
    }
    
    private func store(_ names: [String: PersonName]) {
        guard let data = try? JSONEncoder().encode(names) else { return }
        defaults.set(data, forKey: key)
    }
}
