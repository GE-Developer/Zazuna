//
//  TrackedSheetModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TrackedSheetModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    
    private let router = AppRouter.shared
    private let themeManager = ThemeManager.shared
    
    func body(content: Content) -> some View {
        content
            .environment(\.isSheetContent, true)
            .preferredColorScheme(themeManager.theme.colorScheme)
            .onAppear { router.sheetAppeared() }
            .onDisappear { router.sheetDisappeared() }
            .onChange(of: router.dismissCount) { dismiss() }
    }
}
