//
//  AuthView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthView: View {
    @State private var router = AuthRouter()
    
    var body: some View {
        NavigationStack(path: $router.path) {
            content
                .navigationDestination(for: AuthRoute.self) { route in
                    NavigationLazyView(destination(for: route))
                }
        }
    }
}

// MARK: - Builder
extension AuthView {
    private var content: some View {
        WelcomeView(router: router)
    }
    
    @ViewBuilder
    private func destination(for route: AuthRoute) -> some View {
        switch route {
        case .signIn(let email): SignInView(email: email, router: router)
        case .signUp: SignUpView(router: router)
        case .verifyEmail(let email, let isCodeSent): VerifyEmailView(email: email, isCodeSent: isCodeSent, router: router)
        case .resetPassword(let email): ResetPasswordView(email: email, router: router)
        case .resetCode(let email): ResetCodeView(email: email, router: router)
        }
    }
}
