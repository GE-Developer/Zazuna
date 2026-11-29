//
//  UnsavedFormToken.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

final class UnsavedFormToken: Sendable {
    private let id = UUID()
    
    deinit {
        Task { @MainActor [id] in
            AppRouter.shared.setUnsavedChanges(false, id: id)
        }
    }
    
    @MainActor
    func update(_ hasChanges: Bool) {
        AppRouter.shared.setUnsavedChanges(hasChanges, id: id)
    }
}
