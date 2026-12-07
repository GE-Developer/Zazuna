//
//  LinkStore.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

@MainActor
final class LinkStore {
    private struct Row: Decodable, Sendable {
        let key: String
        let value: String
    }
    
    private var lastRefresh: Date?
    
    static let shared = LinkStore()
    
    private let defaults = UserDefaults.standard
    private let cacheKey = AppStorageKey.serverLinks.key
    private let table = "links"
    private let timeout: Duration = .seconds(20)
    private let interval: TimeInterval = 3600
    
    private init() {}
    
    func refresh() async {
        if let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < interval { return }
        let client = SupabaseService.client
        let table = table
        
        do {
            let rows: [Row] = try await Timeout.run(after: timeout) {
                try await client
                    .from(table)
                    .select("key,value")
                    .execute()
                    .value
            }
            lastRefresh = .now
            let links = Dictionary(rows.map { ($0.key, $0.value) }) { first, _ in first }
            defaults.set(links, forKey: cacheKey)
        } catch {
            return
        }
    }
}
