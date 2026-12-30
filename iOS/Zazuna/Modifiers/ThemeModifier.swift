//
//  ThemeModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct ThemeModifier: ViewModifier {
    let theme: AppTheme
    
    func body(content: Content) -> some View {
        content
            .onAppear { apply() }
            .onChange(of: theme) { apply() }
    }
}

// MARK: - Logic
extension ThemeModifier {
    private var style: UIUserInterfaceStyle {
        switch theme {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
    
    private func apply() {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .forEach { $0.overrideUserInterfaceStyle = style }
    }
}
