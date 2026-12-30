//
//  CurrencyManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CurrencyManager {
    @ObservationIgnored var onChange: ((Set<String>) -> Void)?
    
    var baseCode: String {
        didSet { defaults.set(baseCode, forKey: key) }
    }
    
    var entryChoice: String? {
        didSet { defaults.set(entryChoice, forKey: entryKey) }
    }
    
    var entryCode: String {
        entryChoice.flatMap { codes.contains($0) ? $0 : nil } ?? baseCode
    }
    
    var isEntryFollowingBase: Bool {
        entryChoice.map { !codes.contains($0) } ?? true
    }
    
    var snapshot: CurrencySnapshot {
        CurrencySnapshot(baseCode: baseCode, rates: rates)
    }
    
    var conversion: TotalsCalculator.Conversion {
        snapshot.conversion
    }
    
    var exchange: ConversionCalculator.Exchange {
        snapshot.exchange
    }
    
    private(set) var rates: ExchangeRates? {
        didSet { ratesRevision += 1 }
    }
    
    private(set) var ratesRevision = 0
    private(set) var isRefreshing = false
    
    let codes = CurrencyManager.supportedCodes
    
    private static let supportedCodes = Set(Locale.commonISOCurrencyCodes).subtracting(["VEF", "CUC"]).sorted()
    
    private let defaults: UserDefaults
    private let cacheURL: URL
    private let service = ExchangeRateService()
    private let key = AppStorageKey.baseCurrency.key
    private let entryKey = AppStorageKey.entryCurrency.key
    
    init(
        defaults: UserDefaults = .standard,
        cacheURL: URL = .applicationSupportDirectory.appending(path: "ExchangeRates.json"),
        locale: Locale = .current
    ) {
        self.defaults = defaults
        self.cacheURL = cacheURL
        
        let stored = defaults.string(forKey: key)
        let code = stored ?? Self.regionCode(of: locale)
        baseCode = code
        entryChoice = defaults.string(forKey: entryKey)
        
        if stored == nil {
            defaults.set(code, forKey: key)
        }
        
        rates = (try? Data(contentsOf: cacheURL)).flatMap {
            try? JSONDecoder().decode(ExchangeRates.self, from: $0)
        }
    }
    
    func reset() {
        baseCode = Self.regionCode(of: .current)
        entryChoice = nil
    }
    
    func choose(base code: String) {
        baseCode = code
        onChange?([SyncSettingsField.baseCurrency])
    }
    
    func choose(entry choice: String?) {
        entryChoice = choice
        onChange?([SyncSettingsField.entryCurrency])
    }
    
    func convertToBase(_ amount: Decimal, from code: String) -> Decimal? {
        snapshot.toBase(amount, from: code)
    }
    
    func convert(_ amount: Decimal, from source: String, to target: String) -> Decimal? {
        snapshot.convert(amount, from: source, to: target)
    }
    
    func refreshIfNeeded() async {
        guard AppDependencies.now >= rates?.nextUpdateAt ?? .distantPast else { return }
        await refresh()
    }
    
    @discardableResult
    func refresh() async -> Bool {
        guard !isRefreshing else { return false }
        
        isRefreshing = true
        defer { isRefreshing = false }
        
        guard let newRates = await Log.currency.attempt("Exchange rates not loaded", { try await service.fetch() }) else { return false }
        
        rates = newRates
        saveToCache(newRates)
        return true
    }
    
    private static func regionCode(of locale: Locale) -> String {
        guard let code = locale.currency?.identifier, supportedCodes.contains(code) else { return "USD" }
        return code
    }
    
    private func saveToCache(_ rates: ExchangeRates) {
        try? FileManager.default.createDirectory(
            at: cacheURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? JSONEncoder().encode(rates).write(to: cacheURL, options: .atomic)
    }
}

// MARK: - Shared
extension CurrencyManager {
    static var shared: CurrencyManager {
        AppDependencies.scoped?.currency ?? live
    }
    
    private static let live = CurrencyManager()
}

// MARK: - Sync
extension CurrencyManager: SyncSettings {
    var syncFields: [String: SyncValue] {
        [
            SyncSettingsField.baseCurrency: .string(baseCode),
            SyncSettingsField.entryCurrency: entryChoice.map { SyncValue.string($0) } ?? .null
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        if let code = fields[SyncSettingsField.baseCurrency]?.string, codes.contains(code) {
            baseCode = code
        }
        
        if let value = fields[SyncSettingsField.entryCurrency] {
            entryChoice = value.string
        }
    }
}
