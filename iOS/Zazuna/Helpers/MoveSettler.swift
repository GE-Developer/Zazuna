//
//  MoveSettler.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class MoveSettler {
    private(set) var moves = 0
    private(set) var revision = 0
    
    private let settleTime: Duration
    
    init(settleTime: Duration = Metrics.moveSettle) {
        self.settleTime = settleTime
    }
    
    func moved() {
        moves += 1
    }
    
    func settle() async {
        guard moves != revision else { return }
        guard (try? await Task.sleep(for: settleTime)) != nil else { return }
        
        revision = moves
    }
}
