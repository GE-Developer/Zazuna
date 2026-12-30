//
//  ResetCodeViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ResetCodeViewModel {
    var password = "" {
        didSet {
            passwordError = nil
            formError = nil
        }
    }
    
    var canSubmit: Bool {
        code.isComplete && AuthValidator.isValidPassword(password) && !isResending
    }
    
    var canResend: Bool {
        code.canResend && !isResending && !isLoading
    }
    
    var passwordHint: String {
        L10n("Auth.passwordHint \(AuthValidator.minPasswordLength)")
    }
    
    private(set) var passwordError: String?
    private(set) var formError: String?
    private(set) var isPasswordChanged = false
    private(set) var isLoading = false
    private(set) var isResending = false
    
    let code = CodeEntry()
    let email: String
    let title = L10n("Auth.Reset.title")
    let message = L10n("Auth.Reset.sent")
    let passwordTitle = L10n("Auth.newPassword")
    let revealTitle = L10n("Auth.Password.show")
    let submitTitle = L10n("Auth.Reset.save")
    let signInTitle = L10n("Auth.signIn")
    let titles = CommonTitles()
    
    private let auth = AuthManager.shared
    private let router: AuthRouter
    
    init(email: String, router: AuthRouter) {
        self.email = email
        self.router = router
        code.onEdit = { [weak self] in self?.formError = nil }
    }
    
    func start() {
        code.start()
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await auth.resetPassword(email: email, code: code.text, newPassword: password)
        } catch {
            show(error)
        }
    }
    
    func resend() async {
        guard canResend else { return }
        isResending = true
        defer { isResending = false }
        do {
            try await auth.requestPasswordReset(email: email)
            code.resent()
            formError = nil
        } catch {
            show(error)
        }
    }
    
    func showSignIn() {
        router.replace(with: .signIn(email: email))
    }
    
    private func show(_ error: AuthFlowError) {
        guard error != .cancelled else { return }
        code.hideHint()
        switch error {
        case .invalidCode: code.reject(error.message)
        case _ where error.isPasswordRejected: passwordError = error.message
        case .passwordChanged:
            formError = error.message
            isPasswordChanged = true
        case .emailRateLimited:
            code.waitAgain()
            formError = error.message
        default: formError = error.message
        }
    }
}
