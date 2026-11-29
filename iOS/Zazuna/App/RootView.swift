//
//  RootView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    
    @State private var vm = RootViewModel()
    
    var body: some View {
        content
            .environment(vm.language)
            .task(id: scenePhase) { await vm.sceneChanged(isActive: scenePhase == .active, isBackground: scenePhase == .background) }
            .onOpenURL(perform: AppRouter.shared.open)
            .onChange(of: scenePhase) { vm.refreshDay() }
            .onChange(of: vm.timeZoneRevision) { vm.refreshDay() }
            .onChange(of: vm.widgetSource, initial: true) { vm.updateWidgets() }
            .onChange(of: vm.languageID) { vm.rescheduleReminders() }
            .onChange(of: vm.payments, initial: true) { vm.rescheduleReminders() }
            .onChange(of: vm.isPremium) { vm.rescheduleReminders() }
            .onChange(of: vm.premiumUntil) { vm.rescheduleReminders() }
            .task { await vm.start() }
            .task(id: vm.isPremium) { await vm.resetIconIfNeeded() }
    }
}

// MARK: - Builder
extension RootView {
    private var content: some View {
        HomeView()
    }
}
