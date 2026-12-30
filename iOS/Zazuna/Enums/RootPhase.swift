//
//  RootPhase.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum RootPhase: Hashable {
    case loading
    case auth
    case setPassword
    case restoring
    case balanceStart
    case session
    
    var screen: RootPhase {
        self == .restoring ? .loading : self
    }
    
    init(gate: AuthGate, isRestoring: Bool, isAsking: Bool) {
        switch gate {
        case .checking: self = .loading
        case .signingIn: self = .auth
        case .needsPassword: self = .setPassword
        case .signedIn where isRestoring: self = .restoring
        case .signedIn where isAsking: self = .balanceStart
        case .signedIn: self = .session
        }
    }
}
