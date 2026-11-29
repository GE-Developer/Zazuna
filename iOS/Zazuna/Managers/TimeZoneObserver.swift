//
//  TimeZoneObserver.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TimeZoneObserver {
    private(set) var revision = 0
    
    @ObservationIgnored private var actions: [@MainActor () -> Void] = []
    
    static let shared = TimeZoneObserver()
    
    private init() {
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.change() }
        }
    }
    
    func observe(_ action: @escaping @MainActor () -> Void) {
        actions.append(action)
    }
    
    private func change() {
        actions.forEach { $0() }
        revision += 1
    }
}
