//
//  UserDataManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class UserDataManager {
    var hasPending: Bool {
        stack.pendingChanges() > 0
    }
    
    var hasKeptData: Bool {
        defaults.object(forKey: keptKey) != nil
    }
    
    var hasKeptChanges: Bool {
        defaults.object(forKey: keptKey) != nil && stack.pendingChanges() > 0
    }
    
    private(set) var userID: UUID?
    private(set) var resetCount = 0
    
    private var isKeptDataExpired: Bool {
        guard let date = defaults.object(forKey: keptKey) as? Date else { return false }
        return Date.now.timeIntervalSince(date) > keptDataLimit
    }
    
    static let shared = UserDataManager()
    
    private let stack = CoreDataStack.shared
    private let profile = ProfileManager.shared
    private let sync = SyncManager.shared
    private let entitlements = EntitlementManager.shared
    private let links = LinkStore.shared
    private let currency = CurrencyManager.shared
    private let reminders = ReminderManager.shared
    private let widgets = WidgetUpdater.shared
    private let images = RemoteImageStore.shared
    private let router = AppRouter.shared
    private let network = NetworkMonitor.shared
    private let defaults = UserDefaults.standard
    private let flushTimeout: Duration = .seconds(8)
    private let keptDataLimit: TimeInterval = 30 * 24 * 60 * 60
    private let keptKey = AppStorageKey.keptDataSince.key
    private let ownerKey = AppStorageKey.ownerUserID.key
    
    private init() {
        PreferenceSync.shared.start()
        
        network.onReconnect { [weak self] in
            self?.sync.networkRestored()
        }
        
        sync.onReset = { [weak self] _ in
            self?.dataWasReset()
        }
        
        Task { [weak self] in
            await self?.links.refresh()
        }
    }
    
    func activate(userID: UUID) {
        guard self.userID != userID else { return }
        if self.userID != nil {
            deactivate()
        }
        let owner = userID.uuidString.lowercased()
        if defaults.string(forKey: ownerKey) != owner {
            wipe()
            defaults.set(owner, forKey: ownerKey)
        }
        defaults.removeObject(forKey: keptKey)
        self.userID = userID
        profile.activate(userID: userID)
        entitlements.activate()
        sync.start(userID: userID)
    }
    
    func deactivate(keepsFiles: Bool = false) {
        sync.stop()
        entitlements.reset()
        profile.reset()
        router.reset()
        reminders.removeAll()
        widgets.clear()
        if keepsFiles, !isKeptDataExpired {
            markDataKept()
        } else {
            wipe()
        }
        userID = nil
    }
    
    func flush() async -> Bool {
        _ = try? await Timeout.run(after: flushTimeout) { [weak self] in
            await self?.flushAll()
        }
        return !hasPending
    }
    
    func appBecameActive() {
        sync.becameActive()
        Task { [weak self] in
            await self?.links.refresh()
            guard self?.userID != nil else { return }
            await self?.entitlements.refresh()
        }
    }
    
    func wipeAllData() async throws {
        router.holdLinks()
        defer { router.releaseLinks() }
        try await sync.wipeData()
    }
    
    func appMovedToBackground() {
        sync.movedToBackground()
    }
    
    private func flushAll() async {
        guard userID != nil else { return }
        await sync.flush()
    }
    
    private func dataWasReset() {
        router.reset()
        reminders.removeAll()
        widgets.clear()
        images.removeAll()
        resetCount += 1
    }
    
    private func wipe() {
        stack.erase()
        images.removeAll()
        for key in AppStorageKey.allCases where key.isUserScoped {
            defaults.removeObject(forKey: key.key)
        }
        currency.reset()
        URLCache.shared.removeAllCachedResponses()
    }
    
    private func markDataKept() {
        guard defaults.string(forKey: ownerKey) != nil, defaults.object(forKey: keptKey) == nil else { return }
        defaults.set(Date.now, forKey: keptKey)
    }
}
