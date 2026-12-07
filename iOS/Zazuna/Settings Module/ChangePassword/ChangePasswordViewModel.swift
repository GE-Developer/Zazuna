//
//  ChangePasswordViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ChangePasswordViewModel {
    var currentPassword = "" {
        didSet {
            currentError = nil
            formError = nil
        }
    }
    
    var newPassword = "" {
        didSet {
            newError = nil
            formError = nil
        }
    }
    
    var isChanged = false
    
    var canSubmit: Bool {
        AuthValidator.isValidPassword(currentPassword) && AuthValidator.isValidPassword(newPassword)
    }
    
    var passwordHint: String {
        L10n("Auth.passwordHint \(AuthValidator.minPasswordLength)")
    }
    
    private(set) var currentError: String?
    private(set) var newError: String?
    private(set) var formError: String?
    private(set) var isLoading = false
    
    let title = L10n("Password.title")
    let message = L10n("Password.message")
    let currentTitle = L10n("Password.current")
    let newTitle = L10n("Auth.newPassword")
    let revealTitle = L10n("Auth.Password.show")
    let saveTitle = L10n("PaymentForm.save")
    let changedTitle = L10n("Password.Changed.title")
    let changedMessage = L10n("Password.Changed.message")
    let okTitle = L10n("Payments.Action.ok")
    let doneTitle = L10n("Payments.Action.done")
    
    private let auth = AuthManager.shared
    
    func submit() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await auth.changePassword(current: currentPassword, new: newPassword)
            currentPassword = ""
            newPassword = ""
            isChanged = true
        } catch {
            show(error)
        }
    }
    
    private func show(_ error: AuthFlowError) {
        switch error {
        case .cancelled: break
        case .wrongPassword: currentError = error.message
        case _ where error.isPasswordRejected || error == .samePassword: newError = error.message
        default: formError = error.message
        }
    }
}
