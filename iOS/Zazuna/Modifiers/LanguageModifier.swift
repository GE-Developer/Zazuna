//
//  LanguageModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LanguageModifier: ViewModifier {
    let manager: LanguageManager
    
    func body(content: Content) -> some View {
        content
            .environment(\.locale, manager.locale)
            .environment(\.layoutDirection, direction)
    }
}

// MARK: - Logic
extension LanguageModifier {
    private var direction: LayoutDirection {
        manager.isRightToLeft ? .rightToLeft : .leftToRight
    }
}

extension View {
    func language(_ manager: LanguageManager) -> some View {
        modifier(LanguageModifier(manager: manager))
    }
}
