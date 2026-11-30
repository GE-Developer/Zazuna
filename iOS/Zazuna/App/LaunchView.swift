//
//  LaunchView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LaunchView: View {
    @State private var vm = LaunchViewModel()
    
    var body: some View {
        content
            .tint(Color.zazuna.accent)
            .fixedTextSize()
            .language(LanguageManager.shared)
            .theme(ThemeManager.shared.theme)
            .statusBarHidden(vm.isStatusBarHidden)
    }
}

// MARK: - Builder
extension LaunchView {
    @ViewBuilder
    private var content: some View {
        if vm.isReady {
            RootView()
        } else {
            failure
        }
    }
    
    private var failure: some View {
        EmptyStateView(image: Image.system.storeFailure, title: vm.title, message: vm.message) {
            Button(vm.retryTitle, action: retry)
                .prominentButtonStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.zazuna.background)
    }
}

// MARK: - Logic
extension LaunchView {
    private func retry() {
        vm.retry()
        
        guard !vm.isReady else { return }
        AccessibilityNotification.Announcement(vm.title).post()
    }
}
