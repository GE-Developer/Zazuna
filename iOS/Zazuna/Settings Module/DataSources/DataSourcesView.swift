//
//  DataSourcesView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DataSourcesView: View {
    @State private var vm = DataSourcesViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .confirmAlert(
                vm.confirmTitle,
                isPresented: $vm.isConfirming,
                actionTitle: vm.withdrawTitle,
                cancelTitle: vm.titles.cancel,
                message: vm.confirmMessage
            ) {
                withdraw()
            }
            .errorAlert(vm.errorTitle, okTitle: vm.titles.ok, message: $vm.errorMessage)
            .onAppear { vm.appeared() }
    }
}

// MARK: - Builder
extension DataSourcesView {
    private var content: some View {
        List(vm.sources) { section($0) }
            .listScreenStyle()
    }
    
    private func section(_ source: DataSource) -> some View {
        Section {
            if source == .exchangeRates {
                SettingsRow(title: vm.dateTitle, image: Image.system.calendar, value: vm.dateText)
            }
            
            ExternalRow(
                title: source.name,
                image: Image.system.link,
                value: source.license,
                url: source.link.url
            )
            
            if source == .ai, vm.canWithdraw {
                withdrawal
            }
        } header: {
            SectionTitle(title: source.title, isSecondary: true)
        } footer: {
            Text(source.message)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var withdrawal: some View {
        Button {
            vm.requestWithdrawal()
        } label: {
            SettingsRow(title: vm.withdrawTitle, image: Image.system.privacy, isDestructive: true, isBusy: vm.isWithdrawing)
        }
        .disabled(vm.isWithdrawing)
    }
}

// MARK: - Logic
extension DataSourcesView {
    private func withdraw() {
        Task {
            await vm.withdraw()
        }
    }
}
