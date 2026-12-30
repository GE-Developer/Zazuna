//
//  SettingKey.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum SettingKey: String, Codable, Sendable {
    case name
    case theme
    case accent
    case appIcon = "app_icon"
    case backgroundAnimation = "background_animation"
    case backgroundIntensity = "background_intensity"
    case haptics
    case balance
    case language
    case mainCurrency = "main_currency"
    case entryCurrency = "entry_currency"
}
