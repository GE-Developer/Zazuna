//
//  AccentColorManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AccentColorManager {
    @ObservationIgnored var onChange: (() -> Void)?
    
    var currentColor: AccentColor {
        didSet {
            defaults.set(currentColor.id, forKey: key)
            onChange?()
        }
    }
    
    static let shared = AccentColorManager()
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.accentColor.key
    
    private init() {
        currentColor = AccentColor(storedValue: defaults.string(forKey: key))
    }
}
