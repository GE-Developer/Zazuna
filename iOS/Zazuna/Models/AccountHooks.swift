//
//  AccountHooks.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AccountHooks {
    let signedIn: @MainActor (UUID) -> Void
    let signedOut: @MainActor () -> Void
    let clearDevice: @MainActor () -> Void
    let eraseHistory: @MainActor () -> Void
    let clearAssistant: @MainActor () -> Void
    let refreshLinks: @MainActor () async -> Void
    let refreshGrants: @MainActor () async -> Void
}
