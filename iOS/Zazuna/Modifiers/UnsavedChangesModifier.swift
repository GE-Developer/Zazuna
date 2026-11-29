//
//  UnsavedChangesModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct UnsavedChangesModifier: ViewModifier {
    @State private var token = UnsavedFormToken()
    
    let hasChanges: Bool
    
    func body(content: Content) -> some View {
        content
            .interactiveDismissDisabled(hasChanges)
            .onChange(of: hasChanges, initial: true) { token.update(hasChanges) }
    }
}
