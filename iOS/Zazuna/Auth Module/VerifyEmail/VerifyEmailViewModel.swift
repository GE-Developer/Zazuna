//
//  VerifyEmailViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class VerifyEmailViewModel {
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
    
    var isCodeComplete: Bool {
        AuthValidator.isValidCode(code)
    }
    
    var canSubmit: Bool {
        isCodeComplete && !isResending
    }
    
    var canResend: Bool {
        timer.isReady && !isResending && !isLoading
    }
    
    var resendTitle: String {
        timer.isReady ? L10n("Auth.Verify.resend") : L10n("Auth.Verify.resendIn \(timer.secondsLeft)")
    }
    
    private(set) var codeError: String?
    private(set) var codeHint: String?
    private(set) var formError: String?
    private(set) var sentCount = 0
    private(set) var isLoading = false
    private(set) var isResending = false
    
    private var hasStarted = false
    
    let email: String
    let isCodeSent: Bool
    let message: String
    let title = L10n("Auth.Verify.title")
    let codeTitle = L10n("Auth.code")
    let submitTitle = L10n("Auth.Verify.submit")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    private let router: AuthRouter
    private let timer = ResendTimer()
    
    init(email: String, isCodeSent: Bool, router: AuthRouter) {
        self.email = email
        self.isCodeSent = isCodeSent
        self.router = router
        message = isCodeSent ? L10n("Auth.Verify.sent \(AuthValidator.codeLength)") : L10n("Auth.Verify.pending")
    }
    
    func start() {
        guard isCodeSent, !hasStarted else { return }
        hasStarted = true
        timer.start()
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        codeError = nil
        formError = nil
        defer { isLoading = false }
        do {
            try await auth.verifySignUp(email: email, code: code, password: router.pendingPassword)
            router.pendingPassword = nil
        } catch {
            show(error)
        }
    }
    
    func resend() async {
        guard canResend else { return }
        isResending = true
        defer { isResending = false }
        do {
            try await auth.resendSignUpCode(email: email)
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
    
    private func show(_ error: AuthFlowError) {
        switch error {
        case .cancelled: break
        case .invalidCode:
            codeHint = nil
            code = ""
            codeError = error.message
        case .emailRateLimited:
            codeHint = nil
            timer.start()
            formError = error.message
        default:
            codeHint = nil
            formError = error.message
        }
    }
}
