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
    @ObservationIgnored private var actions: [@MainActor () -> Void] = []
    
    private(set) var revision = 0
    
    static let shared = TimeZoneObserver()
    
    init(center: NotificationCenter = .default) {
        center.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main) { [weak self] _ in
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
