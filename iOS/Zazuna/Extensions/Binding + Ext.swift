//
//  Binding + Ext.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

extension Binding<Bool> {
    @MainActor
    func endSearch(then action: @escaping () -> Void) {
        guard wrappedValue else {
            action()
            return
        }
        
        wrappedValue = false
        
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            action()
        }
    }
}
