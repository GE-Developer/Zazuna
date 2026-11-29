//
//  LanguageViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class LanguageViewModel {
    var searchText = ""
    var isSearching = false
    
    var title: String {
        L10n("Language.title")
    }
    
    var searchPrompt: String {
        L10n("Payments.Search.prompt")
    }
    
    var emptyTitle: String {
        L10n("Currency.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Payments.Search.empty")
    }
    
    var pinned: [Language] {
        shown.filter { $0.id == pinnedID }
    }
    
    var others: [Language] {
        shown.filter { $0.id != pinnedID }
    }
    
    var isEmpty: Bool {
        shown.isEmpty
    }
    
    private var shown: [Language] {
        guard !query.isEmpty else { return languages }
        
        return languages.filter { language in
            [language.name, language.localizedName, openingNames[language.id] ?? ""]
                .contains { $0.localizedStandardContains(query) }
        }
    }
    
    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }
    
    private var languages: [Language]
    
    private let pinnedID: String
    private let openingNames: [String: String]
    private let manager = LanguageManager.shared
    private let haptics = HapticsManager.shared
    
    init() {
        let id = LanguageManager.shared.currentLanguageID
        let languages = Language.available(in: .main, current: id)
        
        self.languages = languages
        pinnedID = id
        openingNames = Dictionary(uniqueKeysWithValues: languages.map { ($0.id, $0.localizedName) })
    }
    
    func isSelected(_ language: Language) -> Bool {
        manager.currentLanguageID == language.id
    }
    
    func select(_ language: Language) {
        guard !isSelected(language) else { return }
        
        haptics.selectionChanged()
        manager.currentLanguageID = language.id
        languages = Language.available(in: .main, current: language.id)
    }
}
