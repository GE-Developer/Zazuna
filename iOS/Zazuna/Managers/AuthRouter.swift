//
//  AuthRouter.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class AuthRouter {
    var path: [AuthRoute] = []
    var pendingPassword: String?
    
    func push(_ route: AuthRoute) {
        guard path.last != route else { return }
        path.append(route)
    }
    
    func push(_ route: AuthRoute, from origin: [AuthRoute]) {
        guard path == origin else { return }
        push(route)
    }
    
    func replace(with route: AuthRoute) {
        path = [route]
    }
    
    func verify(email: String, isCodeSent: Bool, password: String?, from origin: [AuthRoute]) {
        guard path == origin else { return }
        pendingPassword = password
        push(.verifyEmail(email: email, isCodeSent: isCodeSent))
    }
}
