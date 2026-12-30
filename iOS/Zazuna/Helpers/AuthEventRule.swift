//
//  AuthEventRule.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AuthEventRule {
    static func step(for event: AuthEventKind, sessionUserID: UUID?, currentUserID: UUID?, state: AuthState) -> AuthStep {
        switch event {
        case .initialSession:
            return sessionUserID == nil ? .signOutKeepingData : .resume
        case .signedIn:
            return sessionUserID == nil ? .ignore : .activate
        case .refreshed:
            guard let sessionUserID else { return .ignore }
            guard state != .checking else { return .activate }
            return sessionUserID == currentUserID ? .updateDetails : .endStraySession
        case .signedOut:
            return .endSession
        case .ignored:
            return .ignore
        }
    }
}
