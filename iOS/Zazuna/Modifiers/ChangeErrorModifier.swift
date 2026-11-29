//
//  ChangeErrorModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangeErrorModifier: ViewModifier {
    @Bindable var changes: ChangeRunner
    
    func body(content: Content) -> some View {
        content
            .alert(changes.errorTitle, isPresented: $changes.isShowingError) {
                Button(changes.okTitle) {}
            }
    }
}
