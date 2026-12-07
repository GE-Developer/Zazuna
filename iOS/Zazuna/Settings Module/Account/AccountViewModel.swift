//
//  AccountViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import Foundation

@MainActor
@Observable
final class AccountViewModel {
    var isShowingDeletion = false
    var isConfirmingSignOut = false
    var isConfirmingUnsynced = false
    var isConfirmingUnlink = false
    var isConfirmingWipe = false
    var errorMessage: String?
    
    var name: String? {
        profile.name
    }
    
    var nameTitle: String {
        NameAction(name: profile.name).title
    }
    
    var email: String {
        auth.email ?? ""
    }
    
    var hasPassword: Bool {
        auth.hasPassword
    }
    
    var isAppleLinked: Bool {
        auth.isAppleAccount
    }
    
    var canUnlinkApple: Bool {
        auth.canUnlinkApple
    }
    
    var syncText: String {
        switch sync.status {
        case .saved: L10n("Sync.status.saved")
        case .saving: L10n("Sync.status.saving")
        case .waiting: L10n("Sync.status.waiting")
        case .failed: L10n("Sync.status.failed")
        case .updateRequired: L10n("Sync.status.update")
        }
    }
    
    private(set) var isSigningOut = false
    private(set) var isLinkingApple = false
    private(set) var isWiping = false
    
    let title = L10n("Account.title")
    let signInMethodsTitle = L10n("Account.SignIn.title")
    let changePasswordTitle = L10n("Account.changePassword")
    let appleTitle = L10n("Account.Apple.title")
    let appleLinkedTitle = L10n("Account.Apple.linked")
    let appleButtonTitle = L10n("Auth.Apple.continue")
    let appleLinkFooter = L10n("Account.Apple.linkFooter")
    let unlinkAppleTitle = L10n("Account.Apple.unlink")
    let unlinkConfirmTitle = L10n("Account.Apple.Unlink.title")
    let unlinkConfirmMessage = L10n("Account.Apple.Unlink.message")
    let signOutTitle = L10n("Account.signOut")
    let signOutConfirmTitle = L10n("Account.SignOut.title")
    let unsyncedTitle = L10n("Account.Unsynced.title")
    let unsyncedMessage = L10n("Account.Unsynced.message")
    let signOutAnywayTitle = L10n("Account.Unsynced.action")
    let deleteTitle = L10n("Account.delete")
    let wipeTitle = L10n("Account.deleteData")
    let wipeFooter = L10n("Account.DeleteData.footer")
    let wipeConfirmTitle = L10n("Account.DeleteData.title")
    let wipeConfirmMessage = L10n("Account.DeleteData.message")
    let wipeActionTitle = L10n("Payments.Action.delete")
    let wipeDoneAnnouncement = L10n("Account.DeleteData.done")
    let syncTitle = L10n("Sync.title")
    let errorTitle = L10n("Auth.Error.title")
    let okTitle = L10n("Payments.Action.ok")
    let cancelTitle = L10n("Payments.Action.cancel")
    
    private let auth = AuthManager.shared
    private let userData = UserDataManager.shared
    private let network = NetworkMonitor.shared
    private let profile = ProfileManager.shared
    private let sync = SyncManager.shared
    private let router = AppRouter.shared
    private let haptics = HapticsManager.shared
    private let apple = AppleAuthorization()
    private let sheetDismissDelay: Duration = .milliseconds(350)
    private let announcementDelay: Duration = .seconds(1)
    
    func prepareApple(_ request: ASAuthorizationAppleIDRequest) {
        apple.prepare(request, asksForName: false)
    }
    
    func linkApple(_ result: Result<ASAuthorizationAppleIDCredential, any Error>) async {
        guard !isLinkingApple else { return }
        isLinkingApple = true
        defer { isLinkingApple = false }
        do {
            let credential = try apple.credential(from: result)
            try await auth.linkApple(credential)
        } catch {
            show(error)
        }
    }
    
    func unlinkApple() async {
        guard !isLinkingApple else { return }
        isLinkingApple = true
        defer { isLinkingApple = false }
        do {
            try await auth.unlinkApple()
        } catch {
            show(error)
        }
    }
    
    func signOut() async {
        guard !isSigningOut else { return }
        isSigningOut = true
        defer { isSigningOut = false }
        if await auth.hasUnsyncedChanges() {
            isConfirmingUnsynced = true
            return
        }
        guard auth.isSignedIn else { return }
        await leave()
    }
    
    func forceSignOut() async {
        await leave()
    }
    
    func requestWipe() {
        guard network.isConnected else {
            errorMessage = L10n("Auth.Error.network")
            return
        }
        isConfirmingWipe = true
    }
    
    func wipe() async -> Bool {
        guard !isWiping else { return false }
        isWiping = true
        defer { isWiping = false }
        do {
            try await userData.wipeAllData()
        } catch {
            haptics.notification(type: .error)
            errorMessage = message(for: error)
            return false
        }
        haptics.notification(type: .success)
        try? await Task.sleep(for: announcementDelay)
        return true
    }
    
    private func message(for error: any Error) -> String {
        if error is SyncUpdateRequired {
            return L10n("Sync.Update.message")
        }
        return network.isConnected ? L10n("Auth.Error.unknown") : L10n("Auth.Error.network")
    }
    
    private func show(_ error: AuthFlowError) {
        guard error != .cancelled else { return }
        errorMessage = error.message
    }
    
    private func leave() async {
        router.isShowingSettings = false
        try? await Task.sleep(for: sheetDismissDelay)
        await auth.signOut()
    }
}
