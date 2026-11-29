//
//  L10n.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
func L10n(_ key: String.LocalizationValue) -> String {
    String(
        localized: key,
        bundle: LanguageManager.shared.bundle,
        locale: LanguageManager.shared.locale
    )
}
