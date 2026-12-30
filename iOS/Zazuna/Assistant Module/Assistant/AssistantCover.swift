//
//  AssistantCover.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssistantCover: View {
    let entry: AssistantEntry
    
    private let router = AppRouter.shared
    private let themeManager = ThemeManager.shared
    
    var body: some View {
        content
            .appSheets(isActive: router.isShowingAssistant)
            .preferredColorScheme(themeManager.theme.colorScheme)
            .onAppear { router.assistantAppeared() }
            .onDisappear { router.assistantDisappeared() }
    }
}

// MARK: - Builder
extension AssistantCover {
    private var content: some View {
        NavigationStack {
            AssistantView(entry: entry)
                .accessibilityAction(.escape) { router.closeAssistant() }
        }
        .barStyle()
    }
}
