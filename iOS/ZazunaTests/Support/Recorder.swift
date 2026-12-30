//
//  Recorder.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation

final class Recorder<Value: Sendable>: @unchecked Sendable {
    private var stored: [Value] = []
    private let lock = NSLock()
    
    var values: [Value] {
        lock.withLock { stored }
    }
    
    func append(_ value: Value) {
        lock.withLock { stored.append(value) }
    }
}
