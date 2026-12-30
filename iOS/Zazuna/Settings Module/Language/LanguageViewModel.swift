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
    var title: String {
        L10n("Language.title")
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
        languages.filter { search.matches($0.name, $0.localizedName, openingNames[$0.id] ?? "") }
    }
    
    private var languages: [Language]
    
    let search = SearchState()
    let titles = CommonTitles()
    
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
        
        haptics.play(.selection)
        manager.currentLanguageID = language.id
        languages = Language.available(in: .main, current: language.id)
    }
}
