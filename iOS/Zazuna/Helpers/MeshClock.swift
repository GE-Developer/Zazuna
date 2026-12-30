//
//  MeshClock.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class MeshClock {
    private var startedAt: Date?
    private var pausedAt: Date?
    private var pausedTime: TimeInterval = 0
    private var runners: Set<UUID> = []
    
    static let shared = MeshClock()
    
    init(now: Date = AppDependencies.now) {
        pausedAt = now
    }
    
    func begin(at date: Date = AppDependencies.now) {
        guard startedAt == nil else { return }
        startedAt = date
    }
    
    func time(at date: Date) -> TimeInterval {
        (pausedAt ?? date).timeIntervalSinceReferenceDate - pausedTime
    }
    
    func assembly(at date: Date) -> Double {
        guard let startedAt else { return 0 }
        return PolyMesh.assembly(since: startedAt, at: date)
    }
    
    func setRunning(_ isRunning: Bool, id: UUID, at date: Date = AppDependencies.now) {
        let wasRunning = !runners.isEmpty
        
        if isRunning {
            runners.insert(id)
        } else {
            runners.remove(id)
        }
        
        if !wasRunning, !runners.isEmpty, let pausedAt {
            pausedTime += date.timeIntervalSince(pausedAt)
            self.pausedAt = nil
        } else if wasRunning, runners.isEmpty {
            pausedAt = date
        }
    }
}
