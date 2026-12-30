//
//  Log.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import os

enum Log {
    static let sync = logger("sync")
    static let account = logger("account")
    static let store = logger("store")
    static let imports = logger("import")
    static let assistant = logger("assistant")
    static let purchases = logger("purchases")
    static let currency = logger("currency")
    
    static func code(of error: any Error) -> String? {
        guard !(error is CancellationError) else { return nil }
        
        if let code = (error as? SyncRefused)?.code {
            return code
        }
        
        let bridged = error as NSError
        return "\(bridged.domain) \(bridged.code)"
    }
    
    private static func logger(_ area: String) -> Logger {
        Logger(subsystem: "com.ge-developer.zazuna", category: area)
    }
}

// MARK: - Failures
extension Logger {
    func failure(_ event: StaticString, _ error: any Error, code: String? = nil) {
        guard let ownCode = Log.code(of: error) else { return }
        self.error("\(event, privacy: .public): \(code ?? ownCode, privacy: .public) \(String(describing: error), privacy: .private)")
    }
    
    @discardableResult
    func attempt<Value>(_ event: StaticString, _ work: () throws -> Value) -> Value? {
        do {
            return try work()
        } catch {
            failure(event, error)
            return nil
        }
    }
    
    @MainActor
    @discardableResult
    func attempt<Value>(_ event: StaticString, _ work: @MainActor () async throws -> Value) async -> Value? {
        do {
            return try await work()
        } catch {
            failure(event, error)
            return nil
        }
    }
}
