//
//  SessionView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SessionView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    
    @State private var vm = SessionViewModel()
    
    var body: some View {
        content
            .onAppear { vm.start() }
            .onChange(of: scenePhase) { vm.refreshDay() }
            .onChange(of: vm.timeZoneRevision) { vm.refreshDay() }
            .onChange(of: vm.widgetSource, initial: true) { vm.updateWidgets() }
            .onChange(of: vm.languageID) { vm.rescheduleReminders() }
            .onChange(of: vm.payments, initial: true) { vm.rescheduleReminders() }
            .onChange(of: vm.isPremium) { vm.rescheduleReminders() }
            .onChange(of: vm.premiumUntil) { vm.rescheduleReminders() }
            .alert(vm.remoteResetTitle, isPresented: $vm.isShowingRemoteReset) {
                Button(vm.okTitle) {}
            } message: {
                Text(vm.remoteResetMessage)
            }
            .alert(vm.updateTitle, isPresented: $vm.isShowingUpdateNotice) {
                Button(vm.updateActionTitle) {
                    openStore()
                }
                Button(vm.laterTitle, role: .cancel) {}
            } message: {
                Text(vm.updateMessage)
            }
    }
}

// MARK: - Builder
extension SessionView {
    private var content: some View {
        HomeView()
    }
}

// MARK: - Logic
extension SessionView {
    private func openStore() {
        vm.storeURL.map { openURL($0) }
    }
}
