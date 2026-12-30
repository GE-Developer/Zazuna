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
    var isConfirming = false
    var errorMessage: String?
    
    var dateText: String {
        currency.rates.map { days.string($0.updatedAt) } ?? L10n("Rates.none")
    }
    
    var title: String {
        L10n("DataSources.title")
    }
    
    var dateTitle: String {
        L10n("Rates.date")
    }
    
    var withdrawTitle: String {
        L10n("AI.consent.withdraw")
    }
    
    var confirmTitle: String {
        L10n("AI.consent.withdraw.title")
    }
    
    var confirmMessage: String {
        L10n("AI.consent.withdraw.message")
    }
    
    var errorTitle: String {
        L10n("Auth.Error.title")
    }
    
    var canWithdraw: Bool {
        ai.hasConsent
    }
    
    private(set) var isWithdrawing = false
    
    private var days: DayFormatter {
        Formatters.current.day
    }
    
    let sources = DataSource.allCases
    let titles = CommonTitles()
    
    private let ai = AIManager.shared
    private let currency = CurrencyManager.shared
    private let network = NetworkMonitor.shared
    private let haptics = HapticsManager.shared
    
    func appeared() {
        ai.loadQuota()
    }
    
    func requestWithdrawal() {
        haptics.play(.warning)
        isConfirming = true
    }
    
    func withdraw() async {
        guard !isWithdrawing else { return }
        isWithdrawing = true
        defer { isWithdrawing = false }
        
        do {
            try await ai.setConsent(false)
        } catch {
            haptics.play(.error)
            errorMessage = network.isConnected ? L10n("Auth.Error.unknown") : L10n("Auth.Error.network")
            return
        }
        haptics.play(.success)
    }
}
