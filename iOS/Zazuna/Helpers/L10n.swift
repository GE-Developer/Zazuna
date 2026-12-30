//
//  L10n.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
func L10n(_ key: String.LocalizationValue) -> String {
    LanguageManager.localized(
        key,
        bundle: LanguageManager.shared.bundle,
        fallback: LanguageManager.shared.fallbackBundle,
        locale: LanguageManager.shared.locale
    )
}
