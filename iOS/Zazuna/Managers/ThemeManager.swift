//
//  ThemeManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ThemeManager {
    @ObservationIgnored var onChange: (() -> Void)?
    
    var theme: AppTheme {
        didSet {
            defaults.set(theme.id, forKey: key)
            onChange?()
        }
    }
    
    static let shared = ThemeManager()
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.theme.key
    
    private init() {
        theme = AppTheme(rawValue: defaults.string(forKey: key) ?? "") ?? .system
    }
}
