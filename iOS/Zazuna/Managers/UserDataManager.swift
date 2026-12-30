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
    
    private var isNewAccount = false
    
    private var isKeptDataExpired: Bool {
        guard let date = defaults.object(forKey: keptKey) as? Date else { return false }
        return AppDependencies.now.timeIntervalSince(date) > keptDataLimit
    }
    
    private let stack = CoreDataStack.shared
    private let currency = CurrencyManager.shared
    private let balance = BalanceSettings.shared
    private let balanceService = BalanceService.shared
    private let router = AppRouter.shared
    private let defaults = AppDependencies.defaults
    private let sync: SyncManager
    private let images: RemoteImageStore
    private let hooks: AccountHooks
    private let flushTimeout: Duration = .seconds(8)
    private let keptDataLimit: TimeInterval = 30 * 24 * 60 * 60
    private let newAccountAge: TimeInterval = 7 * 24 * 60 * 60
    private let keptKey = AppStorageKey.keptDataSince.key
    private let ownerKey = AppStorageKey.ownerUserID.key
    
    init(sync: SyncManager, images: RemoteImageStore, hooks: AccountHooks) {
        self.sync = sync
        self.images = images
        self.hooks = hooks
        
        currency.onChange = { [weak self] fields in self?.sync.settingsChanged(fields) }
        balance.onChange = { [weak self] in self?.sync.settingsChanged([SyncSettingsField.balance]) }
        sync.onRestored = { [weak self] in self?.askAboutBalance() }
        sync.onSettingsArrived = { [weak self] in self?.askAboutBalance() }
        sync.onReset = { [weak self] _ in self?.dataWasReset() }
        stack.observeChanges { [weak self] in self?.claimData() }
    }
    
    func activate(userID: UUID, createdAt: Date) {
        guard self.userID != userID else { return }
        if self.userID != nil {
            deactivate()
        }
        if defaults.string(forKey: ownerKey) != ownerText(of: userID) {
            wipe()
            hooks.clearAssistant()
        }
        defaults.removeObject(forKey: keptKey)
        self.userID = userID
        claimData()
        hooks.signedIn(userID)
        isNewAccount = AppDependencies.now.timeIntervalSince(createdAt) < newAccountAge
        sync.start(userID: userID)
        if !sync.isRestoring {
            askAboutBalance()
        }
    }
    
    func deactivate(keepsFiles: Bool = false) {
        sync.stop()
        hooks.signedOut()
        clearSessionState()
        if keepsFiles, !isKeptDataExpired {
            markDataKept()
        } else {
            wipe()
        }
        userID = nil
        isNewAccount = false
        balance.reset()
    }
    
    func flush() async -> Bool {
        await Log.sync.attempt("Changes not sent in time") {
            try await Timeout.run(after: flushTimeout) { [weak self] in
                await self?.flushAll()
            }
        }
        return !hasPending
    }
    
    func appBecameActive() {
        sync.becameActive()
        Task { [weak self] in
            await self?.hooks.refreshLinks()
            guard self?.userID != nil else { return }
            await self?.hooks.refreshGrants()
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
    
    private func claimData() {
        guard let userID, stack.isReady else { return }
        let owner = ownerText(of: userID)
        guard defaults.string(forKey: ownerKey) != owner else { return }
        defaults.set(owner, forKey: ownerKey)
    }
    
    private func ownerText(of userID: UUID) -> String {
        userID.uuidString.lowercased()
    }
    
    private func dataWasReset() {
        clearSessionState()
        images.removeAll()
        hooks.eraseHistory()
        resetCount += 1
    }
    
    private func clearSessionState() {
        router.reset()
        hooks.clearDevice()
        balanceService.reset()
        hooks.clearAssistant()
    }
    
    private func askAboutBalance() {
        balance.ask(isNewAccount: isNewAccount, hasServerSettings: sync.hasServerSettings, hasRecords: stack.hasRecords(besides: [CategoryEntity.self]))
    }
    
    private func wipe() {
        stack.erase()
        images.removeAll()
        hooks.eraseHistory()
        for key in AppStorageKey.allCases where key.isUserScoped {
            defaults.removeObject(forKey: key.key)
        }
        currency.reset()
        balance.reset()
        URLCache.shared.removeAllCachedResponses()
    }
    
    private func markDataKept() {
        guard defaults.string(forKey: ownerKey) != nil, defaults.object(forKey: keptKey) == nil else { return }
        defaults.set(AppDependencies.now, forKey: keptKey)
    }
}
