//
//  RootViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class RootViewModel {
    var phase: RootPhase {
        RootPhase(gate: auth.gate, isRestoring: sync.isRestoring, isAsking: balance.isAsking)
    }
    
    var restoringTitle: String {
        L10n("Sync.restoring")
    }
    
    var restoredCount: Int {
        sync.restoredCount
    }
    
    var restoredText: String {
        L10n("\(sync.restoredCount) Export.records")
    }
    
    var sessionID: String {
        "\(auth.userID?.uuidString ?? "")-\(userData.resetCount)"
    }
    
    var languageID: String {
        language.currentLanguageID
    }
    
    var iconCheck: [Bool] {
        [purchases.isPremium, purchases.isResolved]
    }
    
    let language = LanguageManager.shared
    
    private let auth = AuthManager.shared
    private let userData = UserDataManager.shared
    private let sync = SyncManager.shared
    private let balance = BalanceSettings.shared
    private let purchases = PurchaseManager.shared
    private let store = StoreManager.shared
    private let currency = CurrencyManager.shared
    private let icons = AppIconManager.shared
    
    func start() {
        store.configure()
        auth.start()
    }
    
    func appBecameActive() {
        userData.appBecameActive()
        auth.revalidateIfNeeded()
        store.retryIdentity()
    }
    
    func watchSession() async {
        await auth.watchSession()
    }
    
    func resetIconIfNeeded() async {
        await icons.resetIfNeeded()
    }
    
    func sceneChanged(isActive: Bool, isBackground: Bool) async {
        if isBackground {
            userData.appMovedToBackground()
        }
        guard isActive else { return }
        await currency.refreshIfNeeded()
    }
}
