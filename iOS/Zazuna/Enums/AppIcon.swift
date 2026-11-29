//
//  AppIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AppIcon: String, CaseIterable, Identifiable {
    case light
    case dark
    
    var id: String { rawValue }
    
    var alternateName: String? {
        switch self {
        case .light: nil
        case .dark: "AppIconBlack"
        }
    }
    
    var previewName: String {
        switch self {
        case .light: "AppIconWhitePreview"
        case .dark: "AppIconBlackPreview"
        }
    }
    
    var isPremium: Bool {
        self != .light
    }
    
    @MainActor
    var title: String {
        switch self {
        case .light: L10n("AppIcon.light")
        case .dark: L10n("AppIcon.dark")
        }
    }
}
