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
            .onAppear(perform: apply)
            .onChange(of: theme) { apply() }
    }
    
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
            .flatMap(\.windows)
            .forEach { $0.overrideUserInterfaceStyle = style }
    }
}
