//
//  BackgroundTaskManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class BackgroundTaskManager {
    private var task: Int?
    private var held: [String: (id: Int?, count: Int)] = [:]
    
    static let shared = BackgroundTaskManager()
    
    private let name = "Zazuna.sync"
    
    private init() {}
    
    func begin() {
        guard task == nil else { return }
        task = beginTask(name) { [weak self] in
            self?.end()
        }
    }
    
    func end() {
        guard let task else { return }
        endTask(task)
        self.task = nil
    }
    
    func hold(_ name: String) {
        var entry = held[name] ?? (nil, 0)
        entry.count += 1
        if entry.id == nil {
            entry.id = beginTask(name) { [weak self] in
                self?.expire(name)
            }
        }
        held[name] = entry
    }
    
    func release(_ name: String) {
        guard var entry = held[name] else { return }
        entry.count -= 1
        guard entry.count <= 0 else {
            held[name] = entry
            return
        }
        held[name] = nil
        if let id = entry.id {
            endTask(id)
        }
    }
    
    private func expire(_ name: String) {
        guard let id = held[name]?.id else { return }
        held[name]?.id = nil
        endTask(id)
    }
    
    private func beginTask(_ name: String, onExpire: @escaping @MainActor @Sendable () -> Void) -> Int? {
        #if canImport(UIKit)
        let id = UIApplication.shared.beginBackgroundTask(withName: name, expirationHandler: onExpire)
        return id == .invalid ? nil : id.rawValue
        #else
        return nil
        #endif
    }
    
    private func endTask(_ id: Int) {
        #if canImport(UIKit)
        UIApplication.shared.endBackgroundTask(UIBackgroundTaskIdentifier(rawValue: id))
        #endif
    }
}
