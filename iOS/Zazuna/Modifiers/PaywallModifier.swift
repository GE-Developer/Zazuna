//
//  PaywallModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaywallModifier: ViewModifier {
    @Binding var reason: PaywallReason?
    let onDismiss: @MainActor () -> Void
    
    func body(content: Content) -> some View {
        content
            .sheet(item: $reason, onDismiss: { onDismiss() }) { reason in
                NavigationLazyView(PaywallView(reason: reason))
                    .trackedSheet()
                    .presentationSizing(.page)
            }
    }
}
