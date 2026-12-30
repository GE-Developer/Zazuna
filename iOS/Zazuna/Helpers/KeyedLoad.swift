//
//  KeyedLoad.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
enum KeyedLoad {
    static func value<Value>(key: () -> [AnyHashable], load: @MainActor () async throws -> Value) async -> (key: [AnyHashable], value: Value)? {
        while !Task.isCancelled {
            let started = key()
            guard let value = await Log.store.attempt("Screen data not loaded", load), !Task.isCancelled else { return nil }
            if key() == started { return (started, value) }
        }
        
        return nil
    }
}
