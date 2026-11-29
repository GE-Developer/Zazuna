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
        L10n("Payments.Action.ok")
    }
    
    private let haptics = HapticsManager.shared
    
    @discardableResult
    func run(_ feedback: ChangeFeedback = .light, _ change: () throws -> Void) -> Bool {
        do {
            try change()
            give(feedback)
            return true
        } catch {
            isShowingError = true
            haptics.notification(type: .error)
            return false
        }
    }
    
    private func give(_ feedback: ChangeFeedback) {
        switch feedback {
        case .success: haptics.notification(type: .success)
        case .light: haptics.impact(style: .light)
        }
    }
}
