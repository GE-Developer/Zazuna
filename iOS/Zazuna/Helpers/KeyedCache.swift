//
//  KeyedCache.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class KeyedCache<Value> {
    private var key: [AnyHashable]?
    private var value: Value?
    
    func value(for key: [AnyHashable], make: () -> Value) -> Value {
        if key == self.key, let value { return value }
        
        let made = make()
        value = made
        self.key = key
        return made
    }
}
