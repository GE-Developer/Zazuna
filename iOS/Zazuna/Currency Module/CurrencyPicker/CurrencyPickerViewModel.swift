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
    var currencies: [Currency] {
        allCurrencies.filter { search.matches($0.code, $0.name, $0.country ?? "") }
    }
    
    var searchPrompt: String {
        L10n("Currency.Search.prompt")
    }
    
    var emptyMessage: String {
        L10n("Currency.Empty.message")
    }
    
    let search = SearchState()
    let titles = CommonTitles()
    
    private let haptics = HapticsManager.shared
    private let allCurrencies: [Currency]
    
    init() {
        let manager = CurrencyManager.shared
        let factory = CurrencyFactory(locale: LanguageManager.shared.locale)
        let codes = [manager.baseCode] + manager.codes.filter { $0 != manager.baseCode }
        
        allCurrencies = codes.map { factory.currency(for: $0) }
    }
    
    func didSelect() {
        haptics.play(.selection)
    }
    
    func isFollowing(_ selection: String?) -> Bool {
        guard let selection else { return true }
        return !allCurrencies.contains { $0.code == selection }
    }
    
    func title(for currency: Currency) -> String {
        "\(currency.country ?? currency.name) (\(currency.symbol))"
    }
    
    func subtitle(for currency: Currency) -> String {
        "\(currency.name) (\(currency.code))"
    }
}
