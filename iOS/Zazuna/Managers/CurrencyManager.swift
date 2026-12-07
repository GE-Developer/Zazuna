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
    
    private(set) var rates: ExchangeRates?
    private(set) var isRefreshing = false
    
    static let shared = CurrencyManager()
    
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
    
    func reset(locale: Locale = .current) {
        baseCode = Self.regionCode(of: locale)
        entryChoice = nil
    }
    
    func convertToBase(_ amount: Decimal, from code: String) -> Decimal? {
        guard code != baseCode else { return amount }
        return rates?.convert(amount, from: code, to: baseCode)
    }
    
    func convert(_ amount: Decimal, from source: String, to target: String) -> Decimal? {
        guard source != target else { return amount }
        return rates?.convert(amount, from: source, to: target)
    }
    
    func refreshIfNeeded(now: Date = .now) async {
        guard now >= rates?.nextUpdateAt ?? .distantPast else { return }
        await refresh()
    }
    
    @discardableResult
    func refresh() async -> Bool {
        guard !isRefreshing else { return false }
        
        isRefreshing = true
        defer { isRefreshing = false }
        
        guard let newRates = try? await service.fetch() else { return false }
        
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

// MARK: - Sync
extension CurrencyManager: SyncSettings {
    var syncFields: [String: SyncValue] {
        [
            SyncSettingsField.baseCurrency: .string(baseCode),
            SyncSettingsField.entryCurrency: entryChoice.map(SyncValue.string) ?? .null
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
