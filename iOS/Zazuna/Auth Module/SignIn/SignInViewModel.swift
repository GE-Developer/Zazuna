//
//  SignInViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SignInViewModel {
    var email: String {
        didSet {
            emailError = nil
            formError = nil
        }
    }
    
    var password = "" {
        didSet {
            passwordError = nil
            formError = nil
        }
    }
    
    var errorMessage: String?
    
    var canSubmit: Bool {
        AuthValidator.isValidEmail(email) && AuthValidator.isValidPassword(password)
    }
    
    private(set) var emailError: String?
    private(set) var passwordError: String?
    private(set) var formError: String?
    private(set) var isLoading = false
    
    let title = L10n("Auth.SignIn.title")
    let message = L10n("Auth.SignIn.message")
    let emailTitle = L10n("Auth.email")
    let emailPrompt = L10n("Auth.Email.prompt")
    let passwordTitle = L10n("Auth.password")
    let revealTitle = L10n("Auth.Password.show")
    let submitTitle = L10n("Auth.signIn")
    let forgotTitle = L10n("Auth.forgot")
    let errorTitle = L10n("Auth.Error.title")
    let okTitle = L10n("Payments.Action.ok")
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
            try await auth.signIn(email: email, password: password)
        } catch {
            show(error, email: email, origin: origin)
        }
    }
    
    func forgotPassword() {
        router.push(.resetPassword(email: AuthValidator.normalizedEmail(email)))
    }
    
    private func show(_ error: AuthFlowError, email: String, origin: [AuthRoute]) {
        switch error {
        case .cancelled: break
        case .emailNotConfirmed: router.verify(email: email, isCodeSent: false, password: password, from: origin)
        case .invalidCredentials: passwordError = error.message
        case .invalidEmail: emailError = error.message
        case .banned: errorMessage = error.message
        default: formError = error.message
        }
    }
}
