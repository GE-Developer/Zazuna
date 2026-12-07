//
//  SetPasswordViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SetPasswordViewModel {
    var password = "" {
        didSet {
            passwordError = nil
            formError = nil
        }
    }
    
    var canSubmit: Bool {
        AuthValidator.isValidPassword(password)
    }
    
    var email: String? {
        auth.email
    }
    
    var passwordHint: String {
        L10n("Auth.passwordHint \(AuthValidator.minPasswordLength)")
    }
    
    private(set) var passwordError: String?
    private(set) var formError: String?
    private(set) var isLoading = false
    
    let title = L10n("Auth.SetPassword.title")
    let message = L10n("Auth.SetPassword.message")
    let passwordTitle = L10n("Auth.newPassword")
    let revealTitle = L10n("Auth.Password.show")
    let submitTitle = L10n("Auth.Reset.save")
    let doneTitle = L10n("Payments.Action.done")
    let signOutTitle = L10n("Account.signOut")
    
    private let auth = AuthManager.shared
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await auth.setPassword(password)
        } catch {
            show(error)
        }
    }
    
    func signOut() async {
        guard !isLoading else { return }
        await auth.signOut(keepsData: true)
    }
    
    private func show(_ error: AuthFlowError) {
        switch error {
        case .cancelled: break
        case _ where error.isPasswordRejected: passwordError = error.message
        default: formError = error.message
        }
    }
}
