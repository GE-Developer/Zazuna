//
//  LaunchViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class LaunchViewModel {
    var isReady: Bool {
        stack.isReady
    }
    
    var title: String {
        L10n("Store.failed.title")
    }
    
    var message: String {
        stack.failure == .noSpace ? L10n("Store.failed.space") : L10n("Store.failed.message")
    }
    
    var retryTitle: String {
        L10n("Store.retry")
    }

    let isStatusBarHidden = UserDefaults.standard.bool(forKey: AppStorageKey.isStatusBarHidden.key)

    private let stack = CoreDataStack.shared
    private let haptics = HapticsManager.shared
    
    func retry() {
        stack.load()
        haptics.notification(type: stack.isReady ? .success : .error)
    }
}
