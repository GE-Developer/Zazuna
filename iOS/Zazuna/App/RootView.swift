//
//  RootView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm = RootViewModel()
    
    var body: some View {
        content
            .environment(vm.language)
            .animation(.root(reduceMotion: reduceMotion), value: vm.phase)
            .task { vm.start() }
            .task(id: scenePhase) { await vm.sceneChanged(isActive: scenePhase == .active, isBackground: scenePhase == .background) }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await vm.watchSession()
            }
            .task(id: vm.iconCheck) { await vm.resetIconIfNeeded() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                vm.appBecameActive()
            }
            .onOpenURL { AppRouter.shared.open($0) }
    }
}

// MARK: - Builder
extension RootView {
    private var content: some View {
        ZStack {
            phaseView
                .id(vm.phase.screen)
                .transition(transition)
        }
    }
    
    @ViewBuilder
    private var phaseView: some View {
        switch vm.phase {
        case .loading, .restoring:
            launch
        case .auth:
            AuthView()
                .id(vm.languageID)
        case .setPassword:
            SetPasswordView()
                .id(vm.languageID)
        case .balanceStart:
            BalanceStartView()
                .id(vm.languageID)
        case .session:
            SessionView()
                .id(vm.sessionID)
        }
    }
    
    private var launch: some View {
        LoadingScreen(
            isRestoring: vm.phase == .restoring,
            title: vm.restoringTitle,
            count: vm.restoredCount,
            countText: vm.restoredText
        )
    }
}

// MARK: - Logic
extension RootView {
    private var transition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        
        return .asymmetric(
            insertion: .scale(scale: Metrics.rootInsertionScale).combined(with: .opacity),
            removal: .opacity
        )
    }
}
