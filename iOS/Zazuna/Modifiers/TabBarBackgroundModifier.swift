//
//  TabBarBackgroundModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TabBarBackgroundModifier: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    func body(content: Content) -> some View {
        content
            .toolbarBackgroundVisibility(visibility, for: .tabBar)
    }
    
    private var visibility: Visibility {
        horizontalSizeClass == .compact ? .visible : .automatic
    }
}
