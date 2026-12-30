//
//  DataSource.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DataSource: CaseIterable, Identifiable {
    case exchangeRates
    case ai
    case iconSearch
    case serviceLogos
    
    var id: Self { self }
    
    var link: AppLink {
        switch self {
        case .exchangeRates: .exchangeRates
        case .ai: .ai
        case .iconSearch: .iconSearch
        case .serviceLogos: .serviceLogos
        }
    }
    
    var name: String {
        switch self {
        case .exchangeRates: "Currency API"
        case .ai: "OpenAI API"
        case .iconSearch: "iTunes Search API"
        case .serviceLogos: "Simple Icons"
        }
    }
    
    var license: String {
        switch self {
        case .exchangeRates, .serviceLogos: "CC0 1.0"
        case .ai: ""
        case .iconSearch: "Apple"
        }
    }
    
    @MainActor
    var title: String {
        switch self {
        case .exchangeRates: L10n("DataSources.rates")
        case .ai: L10n("DataSources.ai")
        case .iconSearch: L10n("DataSources.icons")
        case .serviceLogos: L10n("DataSources.logos")
        }
    }
    
    @MainActor
    var message: String {
        switch self {
        case .exchangeRates: L10n("DataSources.rates.message")
        case .ai: L10n("DataSources.ai.message")
        case .iconSearch: L10n("DataSources.icons.message")
        case .serviceLogos: L10n("DataSources.logos.message")
        }
    }
}
