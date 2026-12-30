//
//  ExchangeRateService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ExchangeRateService {
    private let endpoints = [Plist.get(.exchangeRatesURL), Plist.get(.exchangeRatesMirrorURL)]
    
    private let updateInterval: TimeInterval = 12 * 60 * 60
    
    func fetch() async throws -> ExchangeRates {
        var lastError: Error = URLError(.badURL)
        
        for endpoint in endpoints.compactMap({ URL(string: $0) }) {
            do {
                return try await fetch(endpoint)
            } catch {
                lastError = error
            }
        }
        
        throw lastError
    }
    
    func decode(_ data: Data, now: Date = .now) throws -> ExchangeRates {
        let response = try JSONDecoder().decode(Response.self, from: data)
        let known = Set(Locale.commonISOCurrencyCodes)
        
        let rates = response.usd.reduce(into: [String: Decimal]()) { rates, entry in
            let code = entry.key.uppercased()
            guard known.contains(code), entry.value > 0 else { return }
            rates[code] = entry.value
        }
        
        guard let date = Calendar.zazuna.date(fromDay: response.date), rates["USD"] == 1 else {
            throw URLError(.cannotParseResponse)
        }
        
        return ExchangeRates(
            rates: rates,
            updatedAt: date,
            nextUpdateAt: now.addingTimeInterval(updateInterval)
        )
    }
    
    private func fetch(_ url: URL) async throws -> ExchangeRates {
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        
        return try decode(data)
    }
}

private struct Response: Decodable {
    let date: String
    let usd: [String: Decimal]
}
