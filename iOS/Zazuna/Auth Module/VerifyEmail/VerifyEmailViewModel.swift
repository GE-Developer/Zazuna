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
    var canSubmit: Bool {
        code.isComplete && !isResending
    }
    
    var canResend: Bool {
        code.canResend && !isResending && !isLoading
    }
    
    private(set) var formError: String?
    private(set) var isLoading = false
    private(set) var isResending = false
    
    let code = CodeEntry()
    let email: String
    let isCodeSent: Bool
    let message: String
    let title = L10n("Auth.Verify.title")
    let submitTitle = L10n("Auth.Verify.submit")
    let titles = CommonTitles()
    
    private let auth = AuthManager.shared
    private let router: AuthRouter
    
    init(email: String, isCodeSent: Bool, router: AuthRouter) {
        self.email = email
        self.isCodeSent = isCodeSent
        self.router = router
        message = isCodeSent ? L10n("Auth.Verify.sent \(AuthValidator.codeLength)") : L10n("Auth.Verify.pending")
        code.onEdit = { [weak self] in self?.formError = nil }
    }
    
    func start() {
        guard isCodeSent else { return }
        code.start()
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        formError = nil
        defer { isLoading = false }
        do {
            try await auth.verifySignUp(email: email, code: code.text, password: router.pendingPassword)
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
            code.resent()
            formError = nil
        } catch {
            show(error)
        }
    }
    
    private func show(_ error: AuthFlowError) {
        guard error != .cancelled else { return }
        code.hideHint()
        switch error {
        case .invalidCode:
            code.reject(error.message)
        case .emailRateLimited:
            code.waitAgain()
            formError = error.message
        default:
            formError = error.message
        }
    }
}
