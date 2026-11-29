//
//  AppTheme.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .system: L10n("AppTheme.system")
        case .light: L10n("AppTheme.light")
        case .dark: L10n("AppTheme.dark")
        }
    }
}
