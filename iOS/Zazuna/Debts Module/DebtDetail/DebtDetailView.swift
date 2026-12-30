//
//  DebtDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtDetailView: View {
    @State private var vm: DebtDetailViewModel
    
    init(debt: Debt) {
        _vm = State(initialValue: DebtDetailViewModel(debt: debt))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .actionAlerts(vm.paymentActions)
            .paywall(Bindable(vm.paymentActions).paywall)
            .closeWhenDeleted(vm.isDeleted)
            .onDayChange { vm.refreshToday() }
    }
}

// MARK: - Builder
extension DebtDetailView {
    private var content: some View {
        List {
            Section {
                debtLine
                header
                
                if !vm.hasPayments && !vm.isRepaid {
                    emptyState
                }
            }
            
            ForEach(vm.groups) { group in
                TotalSection(group: group) { row($0) }
            }
            
            about
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var debtLine: some View {
        DetailTitleLine(title: vm.debt.name, image: Image.system.debt(vm.debt.category), color: vm.item.color) {
            Text(vm.dueLine)
                .foregroundStyle(vm.isOverdue ? Color.zazuna.warning : Color.zazuna.secondaryText)
        }
    }
    
    private var header: some View {
        CostHeader(
            title: vm.leftTitle,
            amount: vm.item.left,
            amountColor: vm.isRepaid ? Color.zazuna.income : Color.zazuna.mainText,
            hasFooter: vm.footerText != nil
        ) {
            caption
        } footer: {
            if let footerText = vm.footerText {
                Text(footerText)
            }
        }
        .clearRow(top: Metrics.spaceL)
    }
    
    private var caption: some View {
        ProgressCaption(
            doneTitle: vm.repaidTitle,
            caption: vm.item.totalText,
            progress: vm.item.progress,
            color: Color.zazuna.share(vm.item.color)
        )
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.payTitle, action: { vm.addPayment() })
            .listRowSeparator(.hidden)
    }
    
    private func row(_ item: DebtPaymentItem) -> some View {
        ActionRow(deleteTitle: vm.paymentActions.deletion.title, open: { vm.open(item) }, delete: { vm.requestDelete(item) }) {
            DebtPaymentRow(item: item, color: vm.item.color)
        } menu: {
            IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.open(item) })
        }
    }
    
    private var about: some View {
        Section {
            Button(action: { vm.edit() }) {
                SettingsRow(title: vm.amountTitle, image: Image.system.debt(vm.debt.category), value: vm.amountText)
            }
            .accessibilityHint(vm.titles.edit)
            
            SettingsRow(title: vm.titles.category, image: Image.system.category, value: vm.categoryText)
            SettingsRow(title: vm.dueTitle, image: Image.system.deadline, value: vm.dueText)
            
            if !vm.debt.note.isEmpty {
                SettingsRow(title: vm.titles.note, image: Image.system.purpose, value: vm.debt.note)
            }
            
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.debt.currencyCode)
            SettingsRow(title: vm.addedTitle, image: Image.system.calendar, value: vm.addedText)
        } header: {
            SectionTitle(title: vm.aboutTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MoreMenu(titles: vm.titles, delete: { vm.requestDelete() }) {
                IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.edit() })
            }
        }
        
        if !vm.isRepaid {
            ToolbarItem(placement: .topBarTrailing) {
                AddButton(title: vm.payTitle, action: { vm.addPayment() })
                    .tint(Color.zazuna.accent)
            }
        }
    }
}
