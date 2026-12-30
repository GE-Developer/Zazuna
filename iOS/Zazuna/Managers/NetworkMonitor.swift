//
//  NetworkMonitor.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import Network

@MainActor
@Observable
final class NetworkMonitor {
    private(set) var isConnected = true
    
    private var handlers: [@MainActor () -> Void] = []
    
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "Zazuna.NetworkMonitor")
    
    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let isConnected = path.status == .satisfied
            Task { @MainActor in
                self?.update(isConnected)
            }
        }
        monitor.start(queue: queue)
    }
    
    func onReconnect(_ handler: @escaping @MainActor () -> Void) {
        handlers.append(handler)
    }
    
    func update(_ isConnected: Bool) {
        let isRestored = isConnected && !self.isConnected
        self.isConnected = isConnected
        guard isRestored else { return }
        handlers.forEach { $0() }
    }
}

// MARK: - Shared
extension NetworkMonitor {
    static var shared: NetworkMonitor {
        AppDependencies.scoped?.network ?? live
    }
    
    private static let live: NetworkMonitor = {
        let monitor = NetworkMonitor()
        monitor.start()
        return monitor
    }()
}
