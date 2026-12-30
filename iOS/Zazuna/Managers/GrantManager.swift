//
//  GrantManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Supabase

@MainActor
@Observable
final class GrantManager {
    private(set) var grant: ServerGrant?
    
    private var lastRefresh: Date?
    private var generation = 0
    
    private var cached: ServerGrant? {
        defaults.data(forKey: cacheKey).flatMap { try? JSONDecoder().decode(ServerGrant.self, from: $0) }
    }
    
    static let shared = GrantManager()
    
    private let purchases = PurchaseManager.shared
    private let defaults = UserDefaults.standard
    private let cacheKey = AppStorageKey.cachedGrant.key
    private let grantFunction = "my_grant"
    private let timeout: Duration = .seconds(20)
    private let interval: TimeInterval = 300
    
    private init() {}
    
    func activate() {
        generation += 1
        lastRefresh = nil
        grant = cached
        purchases.applyGift(grant?.isPremium == true, isResolved: grant != nil)
        Task { await refresh() }
    }
    
    func reset() {
        generation += 1
        lastRefresh = nil
        grant = nil
        defaults.removeObject(forKey: cacheKey)
        purchases.applyGift(false, isResolved: false)
    }
    
    func refresh() async {
        if let lastRefresh, Date.now.timeIntervalSince(lastRefresh) < interval { return }
        let generation = generation
        let function = grantFunction
        
        do {
            let rows: [ServerGrant] = try await SupabaseService.request(timeout: timeout) { db, _ in
                try await db
                    .rpc(function)
                    .execute()
                    .value
            }
            guard self.generation == generation else { return }
            lastRefresh = .now
            apply(rows.first ?? ServerGrant.none)
        } catch {
            Log.account.failure("Grant not received", error, code: (error as? PostgrestError)?.code)
        }
    }
    
    private func apply(_ grant: ServerGrant) {
        self.grant = grant
        
        if let data = try? JSONEncoder().encode(grant) {
            defaults.set(data, forKey: cacheKey)
        }
        
        purchases.applyGift(grant.isPremium, isResolved: true)
    }
}
