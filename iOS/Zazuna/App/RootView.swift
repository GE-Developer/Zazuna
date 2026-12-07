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
            .task { await vm.start() }
            .task(id: scenePhase) { await vm.sceneChanged(isActive: scenePhase == .active, isBackground: scenePhase == .background) }
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await vm.watchSession()
            }
            .task(id: vm.isPremium) { await vm.resetIconIfNeeded() }
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                vm.appBecameActive()
            }
            .onOpenURL(perform: AppRouter.shared.open)
    }
}

// MARK: - Builder
extension RootView {
    private var content: some View {
        ZStack {
            phaseView
                .id(vm.phase)
                .transition(transition)
        }
    }
    
    @ViewBuilder
    private var phaseView: some View {
        switch vm.phase {
        case .loading:
            loading
        case .auth:
            AuthView()
                .id(vm.languageID)
        case .setPassword:
            SetPasswordView()
                .id(vm.languageID)
        case .restoring:
            restoring
        case .session:
            SessionView()
                .id(vm.sessionID)
        }
    }
    
    private var loading: some View {
        Color.zazuna.background
            .overlay { Image.launchLogo }
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
    
    private var restoring: some View {
        ZStack {
            loading
            
            VStack(spacing: Metrics.spaceM) {
                ProgressView()
                Text(vm.restoringTitle)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Metrics.listMargin)
            .padding(.bottom, Metrics.spaceXL)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Logic
extension RootView {
    private var transition: AnyTransition {
        .asymmetric(
            insertion: .scale(scale: Metrics.rootInsertionScale).combined(with: .opacity),
            removal: .opacity
        )
    }
}
