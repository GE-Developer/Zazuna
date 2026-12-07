//
//  AuthRoute.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum AuthRoute: Hashable {
    case signIn(email: String = "")
    case signUp
    case verifyEmail(email: String, isCodeSent: Bool)
    case resetPassword(email: String)
    case resetCode(email: String)
}
