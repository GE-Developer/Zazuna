//
//  BalanceView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct BalanceView: View {
    @State private var vm = BalanceViewModel()
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .balanceForm($vm.form)
            .closeWhenDeleted(!vm.isOn)
            .onDayChange { vm.refreshToday() }
            .task(id: vm.stepsKey) { await vm.loadSteps() }
    }
}

// MARK: - Builder
extension BalanceView {
    private var content: some View {
        List {
            Section {
                header
            }
            
            ForEach(vm.groups) { section($0) }
        }
        .compactTopMargin()
        .listScreenStyle()
    }
    
    @ViewBuilder
    private var header: some View {
        let item = vm.header
        
        CostHeader(
            title: vm.title,
            amount: item?.amount ?? .noValue,
            amountColor: item?.hasValue == true ? Color.zazuna.mainText : Color.zazuna.secondaryText,
            amountValue: item?.amount.spokenText ?? "",
            hasFooter: item?.footnote != nil
        ) {
            EmptyView()
        } footer: {
            CostFooter(note: item?.footnote)
        }
        .animation(.feedback) { $0.opacity(item == nil ? 0 : 1) }
        .clearRow(top: Metrics.heroTop)
    }
    
    private func section(_ group: BalanceGroup) -> some View {
        Section {
            CardRows(items: group.items) { row($0) }
        } header: {
            SectionTitle(title: group.title, isSecondary: true)
        }
    }
    
    private func row(_ item: BalanceRowItem) -> some View {
        ActionRow(deleteTitle: vm.actions.deletion.title, open: { vm.open(item) }, delete: { vm.requestDelete(item) }) {
            BalanceRow(item: item)
        } menu: {
            IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.open(item) })
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            AddButton(title: vm.adjustTitle, action: { vm.adjust() })
                .tint(Color.zazuna.accent)
        }
    }
}
