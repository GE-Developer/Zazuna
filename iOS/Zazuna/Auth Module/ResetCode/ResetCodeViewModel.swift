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
    var code = "" {
        didSet {
            let normalized = AuthValidator.normalizedCode(code)
            if normalized != code {
                code = normalized
            } else if !code.isEmpty {
                codeError = nil
                formError = nil
            }
        }
    }
    
    var password = "" {
        didSet {
            passwordError = nil
            formError = nil
        }
    }
    
    var isCodeComplete: Bool {
        AuthValidator.isValidCode(code)
    }
    
    var canSubmit: Bool {
        isCodeComplete && AuthValidator.isValidPassword(password) && !isResending
    }
    
    var canResend: Bool {
        timer.isReady && !isResending && !isLoading
    }
    
    var resendTitle: String {
        timer.isReady ? L10n("Auth.Verify.resend") : L10n("Auth.Verify.resendIn \(timer.secondsLeft)")
    }
    
    var passwordHint: String {
        L10n("Auth.passwordHint \(AuthValidator.minPasswordLength)")
    }
    
    private(set) var codeError: String?
    private(set) var codeHint: String?
    private(set) var passwordError: String?
    private(set) var formError: String?
    private(set) var isPasswordChanged = false
    private(set) var sentCount = 0
    private(set) var isLoading = false
    private(set) var isResending = false
    
    let email: String
    let title = L10n("Auth.Reset.title")
    let message = L10n("Auth.Reset.sent")
    let codeTitle = L10n("Auth.code")
    let passwordTitle = L10n("Auth.newPassword")
    let revealTitle = L10n("Auth.Password.show")
    let submitTitle = L10n("Auth.Reset.save")
    let signInTitle = L10n("Auth.signIn")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    private let timer = ResendTimer()
    private let router: AuthRouter
    
    init(email: String, router: AuthRouter) {
        self.email = email
        self.router = router
    }
    
    func start() {
        guard timer.isReady, sentCount == 0 else { return }
        timer.start()
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await auth.resetPassword(email: email, code: code, newPassword: password)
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
            timer.start()
            sentCount += 1
            code = ""
            codeError = nil
            formError = nil
            codeHint = L10n("Auth.Code.resent")
        } catch {
            show(error)
        }
    }
    
    func showSignIn() {
        router.replace(with: .signIn(email: email))
    }
    
    private func show(_ error: AuthFlowError) {
        codeHint = nil
        switch error {
        case .cancelled: break
        case .invalidCode:
            code = ""
            codeError = error.message
        case _ where error.isPasswordRejected: passwordError = error.message
        case .passwordChanged:
            formError = error.message
            isPasswordChanged = true
        case .emailRateLimited:
            timer.start()
            formError = error.message
        default: formError = error.message
        }
    }
}
