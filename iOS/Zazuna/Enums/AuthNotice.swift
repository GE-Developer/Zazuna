//
//  AuthNotice.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum AuthNotice: Equatable {
    case deleted
    case appleStillLinked
    case banned
    case sessionEnded
    case sessionEndedWithChanges
    
    @MainActor
    var title: String {
        switch self {
        case .deleted, .appleStillLinked: L10n("Delete.Done.title")
        case .banned: L10n("Auth.Notice.banned.title")
        case .sessionEnded, .sessionEndedWithChanges: L10n("Auth.Notice.sessionEnded.title")
        }
    }
    
    @MainActor
    var message: String {
        switch self {
        case .deleted: L10n("Delete.Done.message")
        case .appleStillLinked: L10n("Delete.Done.appleMessage")
        case .banned: L10n("Auth.Notice.banned.message")
        case .sessionEnded: L10n("Auth.Notice.sessionEnded.message")
        case .sessionEndedWithChanges: L10n("Auth.Notice.sessionEnded.pending")
        }
    }
}
