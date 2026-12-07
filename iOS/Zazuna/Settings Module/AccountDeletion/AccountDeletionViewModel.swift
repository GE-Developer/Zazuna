//
//  AccountDeletionViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import AuthenticationServices
import Foundation

@MainActor
@Observable
final class AccountDeletionViewModel {
    var password = "" {
        didSet { passwordError = nil }
    }
    
    var errorMessage: String?
    var isConfirming = false
    var isShowingSubscriptions = false
    
    var isAppleAccount: Bool {
        auth.isAppleAccount
    }
    
    var appleFooter: String {
        auth.hasPassword ? L10n("Delete.appleFooterLinked") : L10n("Delete.appleFooter")
    }
    
    var canDelete: Bool {
        !password.isEmpty && !isDeleting
    }
    
    private(set) var isDeleting = false
    private(set) var passwordError: String?
    
    private var appleCode: String?
    
    let title = L10n("Delete.title")
    let appleTitle = L10n("Auth.Apple.continue")
    let message = L10n("Delete.message")
    let items = [
        DeletionItem(id: "account", title: L10n("Delete.Item.account")),
        DeletionItem(id: "records", title: L10n("Delete.Item.records"))
    ]
    let subscriptionTitle = L10n("Delete.subscription")
    let manageSubscriptionsTitle = L10n("Delete.manageSubscriptions")
    let passwordTitle = L10n("Auth.password")
    let revealTitle = L10n("Auth.Password.show")
    let confirmFooter = L10n("Delete.passwordFooter")
    let deleteTitle = L10n("Delete.action")
    let confirmTitle = L10n("Delete.Confirm.title")
    let confirmMessage = L10n("Delete.Confirm.message")
    let errorTitle = L10n("Auth.Error.title")
    let okTitle = L10n("Payments.Action.ok")
    let cancelTitle = L10n("Payments.Action.cancel")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    private let apple = AppleAuthorization()
    
    func confirmPassword() {
        guard canDelete else { return }
        appleCode = nil
        isConfirming = true
    }
    
    func prepareApple(_ request: ASAuthorizationAppleIDRequest) {
        apple.prepare(request, asksForName: false)
    }
    
    func receiveApple(_ result: Result<ASAuthorizationAppleIDCredential, any Error>) {
        guard !isDeleting else { return }
        let credential: AppleCredential
        do {
            credential = try apple.credential(from: result)
        } catch {
            show(error)
            return
        }
        if let expected = auth.appleUserID, credential.userID != expected {
            show(.appleMismatch)
            return
        }
        guard let code = credential.authorizationCode else {
            show(.appleConfirmationFailed)
            return
        }
        appleCode = code
        isConfirming = true
    }
    
    func delete() async {
        guard !isDeleting else { return }
        let code = appleCode
        if isAppleAccount, code == nil {
            show(.appleConfirmationFailed)
            return
        }
        isDeleting = true
        defer { isDeleting = false }
        do {
            if isAppleAccount {
                appleCode = nil
                try await auth.deleteAccount(password: nil, appleAuthorizationCode: code)
            } else {
                guard !password.isEmpty else { return }
                try await auth.deleteAccount(password: password, appleAuthorizationCode: nil)
            }
        } catch {
            show(error)
        }
    }
    
    private func show(_ error: AuthFlowError) {
        switch error {
        case .cancelled: break
        case .wrongPassword: passwordError = error.message
        default: errorMessage = error.message
        }
    }
}
