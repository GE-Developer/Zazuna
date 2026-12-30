//
//  StorageQueue.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum StorageQueue {
    private static let queue = DispatchQueue(label: "com.ge-developer.zazuna.storage", qos: .utility)
    
    static func run(_ work: @escaping @Sendable () -> Void) {
        queue.async(execute: work)
    }
    
    static func value<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            queue.async {
                continuation.resume(returning: work())
            }
        }
    }
}
