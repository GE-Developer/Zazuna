//
//  BackgroundTaskManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import UIKit

@MainActor
final class BackgroundTaskManager {
    private var task = UIBackgroundTaskIdentifier.invalid
    
    static let shared = BackgroundTaskManager()
    
    private let name = "Zazuna.sync"
    
    private init() {}
    
    func begin() {
        guard task == .invalid else { return }
        task = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
    }
    
    func end() {
        guard task != .invalid else { return }
        UIApplication.shared.endBackgroundTask(task)
        task = .invalid
    }
}
