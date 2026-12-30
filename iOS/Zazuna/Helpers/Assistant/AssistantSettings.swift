//
//  AssistantSettings.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct AssistantSettings: Sendable, Equatable {
    static let mainEntry = "main"
    
    var entryCode: String {
        entryChoice ?? Self.mainEntry
    }
    
    var entryChoice: String?
    var theme: AppTheme
    var accent: AccentColor
    var appIcon: AppIcon
    var isBackgroundAnimated: Bool
    var backgroundIntensity: Double
    var isHapticsOn: Bool
    var languageID: String
}
