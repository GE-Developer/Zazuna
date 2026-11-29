//
//  DataSourcesViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class DataSourcesViewModel {
    var dateText: String {
        currency.rates.map { days.string($0.updatedAt) } ?? L10n("Rates.none")
    }
    
    var title: String {
        L10n("DataSources.title")
    }
    
    var dateTitle: String {
        L10n("Rates.date")
    }
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    let sources = DataSource.allCases
    
    private let currency = CurrencyManager.shared
}
