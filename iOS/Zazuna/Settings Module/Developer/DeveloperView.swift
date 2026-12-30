//
//  DeveloperView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DeveloperView: View {
    @Environment(\.scenePhase) private var scenePhase
    
    @State private var vm = DeveloperViewModel(client: .owner)
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .alert(vm.balanceTitle, isPresented: $vm.isEnteringBalance) {
                balanceEditor
            } message: {
                Text(vm.balanceMessage)
            }
            .errorAlert(vm.errorTitle, okTitle: vm.okTitle, message: $vm.errorMessage)
            .onChange(of: scenePhase) { _, phase in vm.sceneChanged(isBackground: phase == .background) }
            .onDisappear { vm.reset() }
    }
}

// MARK: - Builder
extension DeveloperView {
    private var content: some View {
        Group {
            if let report = vm.report {
                List {
                    totals(of: report)
                    access
                    peopleFilter
                    people
                }
                .refreshable { await vm.refresh() }
            } else {
                List {
                    notice
                    unlock
                }
                .scrollDismissesKeyboard(.immediately)
            }
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    private var notice: some View {
        Section {
            Text(vm.notice)
                .font(.footnote)
                .foregroundStyle(Color.zazuna.secondaryText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var unlock: some View {
        Section {
            SecureField(vm.passwordTitle, text: $vm.password)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit { submitPassword() }
            
            if let message = vm.message {
                FieldMessage(text: message, isError: true)
            }
            
            Button(action: { submitPassword() }) {
                SettingsRow(title: vm.unlockTitle, image: Image.system.unlock, isBusy: vm.isChecking)
            }
            .disabled(!vm.canUnlock)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var access: some View {
        Section {
            SegmentedPicker(title: vm.accessTitle, values: vm.accessOptions, selection: $vm.testTier) { vm.accessLabel($0) }
        } header: {
            SectionTitle(title: vm.accessTitle, isSecondary: true)
        } footer: {
            FormHint(text: vm.accessFooter)
        }
        .clearRow()
    }
    
    private var peopleFilter: some View {
        Section {
            SegmentedPicker(title: vm.peopleTitle, values: vm.peopleOptions, selection: $vm.isSubscribedOnly) { vm.peopleLabel($0) }
        } header: {
            SectionTitle(title: vm.peopleTitle, isSecondary: true)
        }
        .clearRow()
    }
    
    private var people: some View {
        Section {
            ForEach(vm.people) { OwnerPersonRow(item: $0) }
            
            if vm.people.isEmpty {
                Text(vm.nobodyTitle)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .listRowBackground(Color.zazuna.groupBackground)
            }
        } footer: {
            FormHint(text: vm.peopleFooter)
        }
        .listSectionSpacing(Metrics.spaceXXS)
    }
    
    @ViewBuilder
    private var balanceEditor: some View {
        TextField(vm.balancePlaceholder, text: $vm.balance.text)
            .keyboardType(.decimalPad)
        Button(vm.cancelTitle, role: .cancel) {}
        Button(vm.saveTitle, action: { saveBalance() })
            .disabled(!vm.canSaveBalance)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if vm.report != nil {
            ToolbarItem(placement: .primaryAction) {
                IconButton(title: vm.lockTitle, image: Image.system.lock, action: { vm.lock() })
            }
        }
    }
    
    private func totals(of report: OwnerReportItem) -> some View {
        Section {
            summary(
                SummaryItem(title: report.registered, subtitle: vm.registeredTitle),
                SummaryItem(title: report.subscribed, subtitle: vm.subscribedTitle, alignment: .trailing)
            )
            summary(
                SummaryItem(title: report.cost, subtitle: vm.costTitle),
                SummaryItem(title: report.tokens, subtitle: vm.tokensTitle, alignment: .trailing)
            )
            
            Button(action: { vm.enterBalance() }) {
                OpenAIMoneyRow(title: vm.openAITitle, item: report.openAI, isSaving: vm.isSaving)
            }
            .disabled(!report.openAI.canEnter || vm.isSaving)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func summary(_ leading: SummaryItem, _ trailing: SummaryItem) -> some View {
        AdaptiveStack(alignment: .top) {
            leading
        } trailing: {
            trailing
        }
        .rowHeight(.lines)
    }
}

// MARK: - Logic
extension DeveloperView {
    private func submitPassword() {
        Task { await vm.unlock() }
    }
    
    private func saveBalance() {
        Task { await vm.saveBalance() }
    }
}
