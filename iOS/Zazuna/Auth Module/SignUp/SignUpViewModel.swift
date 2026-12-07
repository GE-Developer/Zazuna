//
//  SignUpViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SignUpViewModel {
    var name = "" {
        didSet {
            let clamped = AuthValidator.clampedName(name)
            if clamped != name {
                name = clamped
            }
            formError = nil
        }
    }
    
    var email = "" {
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
    
    var canSubmit: Bool {
        AuthValidator.isValidEmail(email) && AuthValidator.isValidPassword(password)
    }
    
    var passwordHint: String {
        L10n("Auth.passwordHint \(AuthValidator.minPasswordLength)")
    }
    
    private(set) var emailError: String?
    private(set) var passwordError: String?
    private(set) var formError: String?
    private(set) var isLoading = false
    
    let nameTitle = L10n("Auth.name")
    let namePrompt = L10n("Auth.Name.prompt")
    let title = L10n("Auth.SignUp.title")
    let message = L10n("Auth.SignUp.message")
    let emailTitle = L10n("Auth.email")
    let emailPrompt = L10n("Auth.Email.prompt")
    let passwordTitle = L10n("Auth.password")
    let revealTitle = L10n("Auth.Password.show")
    let submitTitle = L10n("Auth.signUp")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    private let router: AuthRouter
    
    init(router: AuthRouter) {
        self.router = router
    }
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        let email = AuthValidator.normalizedEmail(email)
        let origin = router.path
        isLoading = true
        defer { isLoading = false }
        do {
            let needsCode = try await auth.signUp(email: email, password: password, name: name)
            guard needsCode else { return }
            router.verify(email: email, isCodeSent: true, password: password, from: origin)
        } catch {
            show(error, origin: origin)
        }
    }
    
    private func show(_ error: AuthFlowError, origin: [AuthRoute]) {
        switch error {
        case .cancelled: break
        case .emailAlreadyRegistered: emailError = L10n("Auth.Field.registered")
        case .emailRateLimited: router.verify(email: AuthValidator.normalizedEmail(email), isCodeSent: false, password: password, from: origin)
        case .invalidEmail: emailError = error.message
        case _ where error.isPasswordRejected: passwordError = error.message
        default: formError = error.message
        }
    }
}
