//
//  EntitlementManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

@MainActor
final class EntitlementManager {
    private struct Row: Decodable, Sendable {
        let isPremium: Bool
        let expiresAt: String?
        
        enum CodingKeys: String, CodingKey {
            case isPremium = "is_premium"
            case expiresAt = "expires_at"
        }
    }
    
    private var cachedIsActive: Bool {
        (defaults.object(forKey: cacheKey) as? Date).map { $0 > .now } ?? false
    }
    
    private var lastRefresh: Date?
    private var generation = 0
    
    static let shared = EntitlementManager()
    
    private let purchases = PurchaseManager.shared
    private let defaults = UserDefaults.standard
    private let cacheKey = AppStorageKey.cachedEntitlement.key
    private let table = "entitlements"
    private let timeout: Duration = .seconds(20)
    private let interval: TimeInterval = 300
    
    private init() {}
    
    func activate() {
        generation += 1
        lastRefresh = nil
        purchases.applyServerEntitlement(cachedIsActive)
        Task { await refresh() }
    }
    
    func reset() {
        generation += 1
        lastRefresh = nil
        defaults.removeObject(forKey: cacheKey)
        purchases.applyServerEntitlement(false)
    }
    
    func refresh() async {
        if let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < interval { return }
        let generation = generation
        let table = table
        
        do {
            let rows: [Row] = try await SupabaseService.request(timeout: timeout) { db, ownerID in
                try await db
                    .from(table)
                    .select("is_premium,expires_at")
                    .eq("user_id", value: ownerID)
                    .execute()
                    .value
            }
            guard self.generation == generation else { return }
            lastRefresh = .now
            store(rows.first)
            purchases.applyServerEntitlement(cachedIsActive)
        } catch {
            return
        }
    }
    
    private func store(_ row: Row?) {
        guard let row, row.isPremium else {
            defaults.removeObject(forKey: cacheKey)
            return
        }
        
        guard let text = row.expiresAt else {
            defaults.set(Date.distantFuture, forKey: cacheKey)
            return
        }
        
        guard let date = Self.date(from: text) else {
            defaults.removeObject(forKey: cacheKey)
            return
        }
        
        defaults.set(date, forKey: cacheKey)
    }
    
    nonisolated private static func date(from text: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: text.replacing(/\.\d+/, with: ""))
    }
}
