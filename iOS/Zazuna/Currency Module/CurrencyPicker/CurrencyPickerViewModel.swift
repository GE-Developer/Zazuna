//
//  CurrencyPickerViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CurrencyPickerViewModel {
    var searchText = ""
    var isSearching = false
    
    var currencies: [Currency] {
        guard !query.isEmpty else { return allCurrencies }
        
        return allCurrencies.filter { currency in
            [currency.code, currency.name, currency.country ?? ""]
                .contains { $0.localizedStandardContains(query) }
        }
    }
    
    var title: String {
        L10n("Currency.title")
    }
    
    var searchPrompt: String {
        L10n("Currency.Search.prompt")
    }
    
    var emptyTitle: String {
        L10n("Currency.Empty.title")
    }
    
    var emptyMessage: String {
        L10n("Currency.Empty.message")
    }
    
    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }
    
    private let haptics = HapticsManager.shared
    private let allCurrencies: [Currency]
    
    init() {
        let manager = CurrencyManager.shared
        let factory = CurrencyFactory(locale: LanguageManager.shared.locale)
        let codes = [manager.baseCode] + manager.codes.filter { $0 != manager.baseCode }
        
        allCurrencies = codes.map(factory.currency)
    }
    
    func didSelect() {
        haptics.selectionChanged()
    }
    
    func title(for currency: Currency) -> String {
        "\(currency.country ?? currency.name) (\(currency.symbol))"
    }
    
    func subtitle(for currency: Currency) -> String {
        "\(currency.name) (\(currency.code))"
    }
}
