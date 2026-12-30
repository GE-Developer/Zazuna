//
//  AIConsentModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AIConsentModifier: ViewModifier {
    @Bindable var vm: AIConsentViewModel
    
    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $vm.isPresented, onDismiss: { vm.closed() }) {
                AIConsentView(vm: vm)
                    .trackedSheet()
                    .presentationSizing(.page)
            }
    }
}

extension View {
    func aiConsent(_ vm: AIConsentViewModel) -> some View {
        modifier(AIConsentModifier(vm: vm))
    }
}
