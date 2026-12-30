//
//  SessionView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SessionView: View {
    @Environment(\.openURL) private var openURL
    
    @State private var vm = SessionViewModel()
    
    var body: some View {
        content
            .onAppear { vm.start() }
            .onDayChange { vm.refreshDay() }
            .onChange(of: vm.widgetSource, initial: true) { _, source in vm.updateWidgets(source) }
            .task(id: vm.balanceKey) { await vm.refreshBalance() }
            .onChange(of: vm.languageID) { vm.rescheduleReminders() }
            .onChange(of: vm.payments, initial: true) { vm.rescheduleReminders() }
            .onChange(of: vm.isPremium) { vm.rescheduleReminders() }
            .onChange(of: vm.premiumUntil) { vm.rescheduleReminders() }
            .alert(vm.remoteResetTitle, isPresented: $vm.isShowingRemoteReset) {
                Button(vm.titles.ok) {}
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
        guard let url = vm.storeURL else { return }
        openURL(url)
    }
}
