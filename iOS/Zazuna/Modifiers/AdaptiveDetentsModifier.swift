//
//  AdaptiveDetentsModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AdaptiveDetentsModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    func body(content: Content) -> some View {
        content
            .presentationDetents(horizontalSizeClass == .regular ? [.large] : [.medium, .large])
    }
}
