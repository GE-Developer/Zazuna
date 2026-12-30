//
//  AuthGate.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AuthGate {
    case checking
    case signingIn
    case needsPassword
    case signedIn
    
    init(state: AuthState, isFinishingSignUp: Bool, needsPassword: Bool) {
        switch state {
        case .checking: self = .checking
        case .signedOut: self = .signingIn
        case .signedIn where isFinishingSignUp: self = .signingIn
        case .signedIn where needsPassword: self = .needsPassword
        case .signedIn: self = .signedIn
        }
    }
}
