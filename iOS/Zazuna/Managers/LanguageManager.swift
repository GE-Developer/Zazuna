//
//  LanguageManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class LanguageManager {
    var currentLanguageID: String {
        didSet {
            defaults.set([currentLanguageID], forKey: key)
            cachedBundle = Self.makeBundle(for: currentLanguageID)
            locale = Self.makeLocale(for: currentLanguageID)
            isRightToLeft = Language.isRightToLeft(currentLanguageID)
        }
    }
    
    var bundle: Bundle? {
        cachedBundle
    }
    
    private(set) var locale: Locale
    private(set) var isRightToLeft: Bool
    
    private var cachedBundle: Bundle?
    
    static let shared = LanguageManager()
    
    let fallbackBundle: Bundle?
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.language.key
    
    private static let fallbackID = "en"
    private nonisolated static let missingTable = "Missing"
    
    private init() {
        let baseAppLanguage = Bundle.main.developmentLocalization ?? Self.fallbackID
        let baseUserLanguage = Bundle.main.preferredLocalizations.first
        
        let languageID = baseUserLanguage ?? baseAppLanguage
        
        currentLanguageID = languageID
        cachedBundle = Self.makeBundle(for: languageID)
        fallbackBundle = Self.makeBundle(for: Self.fallbackID)
        locale = Self.makeLocale(for: languageID)
        isRightToLeft = Language.isRightToLeft(languageID)
    }
    
    nonisolated static func makeLocale(for languageID: String, base: Locale = .current) -> Locale {
        let language = Locale.Language(identifier: languageID)
        var components = Locale.Components(locale: base)
        components.languageComponents.languageCode = language.languageCode
        components.languageComponents.script = language.script
        return Locale(components: components)
    }
    
    nonisolated static func localized(
        _ key: String.LocalizationValue,
        bundle: Bundle?,
        fallback: Bundle?,
        locale: Locale
    ) -> String {
        let text = String(localized: key, bundle: bundle, locale: locale)
        let raw = String(localized: key, table: missingTable, bundle: bundle, locale: locale)
        
        guard text == raw else { return text }
        return String(localized: key, bundle: fallback, locale: locale)
    }
    
    private static func makeBundle(for languageID: String) -> Bundle? {
        guard let path = Bundle.main.path(
            forResource: languageID,
            ofType: "lproj"
        ) else {
            return .main
        }
        return Bundle(path: path)
    }
}
