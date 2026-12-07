//
//  ResendTimer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ResendTimer {
    var isReady: Bool {
        secondsLeft == 0
    }
    
    private(set) var secondsLeft = 0
    
    private var deadline: ContinuousClock.Instant?
    private var task: Task<Void, Never>?
    
    private let cooldown: Int
    private let clock = ContinuousClock()
    
    init(cooldown: Int = 60) {
        self.cooldown = cooldown
    }
    
    func start() {
        task?.cancel()
        deadline = clock.now.advanced(by: .seconds(cooldown))
        secondsLeft = cooldown
        task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.update()
                if self.secondsLeft == 0 { return }
            }
        }
    }
    
    private func update() {
        guard let deadline else {
            secondsLeft = 0
            return
        }
        let left = clock.now.duration(to: deadline).components
        let seconds = Int(left.seconds) + (left.attoseconds > 0 ? 1 : 0)
        secondsLeft = max(0, seconds)
    }
}
