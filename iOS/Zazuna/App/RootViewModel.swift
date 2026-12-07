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
        switch auth.gate {
        case .checking: .loading
        case .signingIn: .auth
        case .needsPassword: .setPassword
        case .signedIn: sync.isRestoring ? .restoring : .session
        }
    }
    
    var restoringTitle: String {
        L10n("Sync.restoring")
    }
    
    var sessionID: String {
        "\(auth.userID?.uuidString ?? "")-\(userData.resetCount)"
    }
    
    var languageID: String {
        language.currentLanguageID
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    private var wasInBackground = false
    
    let language = LanguageManager.shared
    
    private let auth = AuthManager.shared
    private let userData = UserDataManager.shared
    private let sync = SyncManager.shared
    private let purchases = PurchaseManager.shared
    private let currency = CurrencyManager.shared
    private let icons = AppIconManager.shared
    
    func start() async {
        auth.start()
        await purchases.start()
    }
    
    func appBecameActive() {
        userData.appBecameActive()
        auth.revalidateIfNeeded()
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
        wasInBackground = wasInBackground || isBackground
        guard isActive else { return }
        
        await purchases.refreshOwned()
        
        if wasInBackground {
            await purchases.resetApprovalIfNothingPending()
            wasInBackground = false
        }
        
        await currency.refreshIfNeeded()
    }
}
