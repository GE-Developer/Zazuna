//
//  RootTitleModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RootTitleModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    let title: String
    
    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(horizontalSizeClass == .regular ? .inline : .automatic)
    }
}
