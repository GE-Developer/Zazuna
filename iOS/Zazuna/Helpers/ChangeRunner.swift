//
//  ChangeRunner.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class ChangeRunner {
    var isShowingError = false
    
    var errorTitle: String {
        L10n("Payments.Error.save")
    }
    
    var okTitle: String {
        titles.ok
    }
    
    private let titles = CommonTitles()
    private let haptics = HapticsManager.shared
    
    @discardableResult
    func run(_ feedback: Haptic? = .light, _ change: () throws -> Void) -> Bool {
        do {
            try change()
            return finish(feedback, failure: nil)
        } catch {
            return finish(feedback, failure: error)
        }
    }
    
    @discardableResult
    func run(_ feedback: Haptic? = .light, _ change: @MainActor () async throws -> Void) async -> Bool {
        do {
            try await change()
            return finish(feedback, failure: nil)
        } catch {
            return finish(feedback, failure: error)
        }
    }
    
    private func finish(_ feedback: Haptic?, failure: (any Error)?) -> Bool {
        guard let failure else {
            if let feedback {
                haptics.play(feedback)
            }
            return true
        }
        
        if !(failure is CancellationError) {
            Log.store.failure("Change not saved", failure)
            isShowingError = true
            haptics.play(.error)
        }
        return false
    }
}
