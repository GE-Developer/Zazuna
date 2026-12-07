//
//  ResetPasswordViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ResetPasswordViewModel {
    var email: String {
        didSet {
            emailError = nil
            formError = nil
        }
    }
    
    var canSubmit: Bool {
        AuthValidator.isValidEmail(email)
    }
    
    private(set) var emailError: String?
    private(set) var formError: String?
    private(set) var isLoading = false
    
    let title = L10n("Auth.Reset.title")
    let message = L10n("Auth.Reset.message")
    let emailTitle = L10n("Auth.email")
    let emailPrompt = L10n("Auth.Email.prompt")
    let submitTitle = L10n("Auth.Reset.send")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    private let router: AuthRouter
    
    init(email: String, router: AuthRouter) {
        self.email = email
        self.router = router
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        let email = AuthValidator.normalizedEmail(email)
        let origin = router.path
        isLoading = true
        defer { isLoading = false }
        do {
            try await auth.requestPasswordReset(email: email)
            router.push(.resetCode(email: email), from: origin)
        } catch {
            switch error {
            case .cancelled: break
            case .emailRateLimited: router.push(.resetCode(email: email), from: origin)
            case .invalidEmail: emailError = error.message
            default: formError = error.message
            }
        }
    }
}
