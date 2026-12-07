//
//  DebtDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: DebtDetailViewModel
    
    private let progressHeight: CGFloat = 8
    
    init(debt: Debt) {
        _vm = State(initialValue: DebtDetailViewModel(debt: debt))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .debtAlerts(vm.actions)
            .debtPaymentAlerts(vm.paymentActions)
            .closeWhenDeleted(vm.isDeleted)
            .onDayChange(perform: vm.refreshToday)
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
            
            ForEach(vm.groups, content: section)
            
            about
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var debtLine: some View {
        HStack(spacing: Metrics.iconSpacing) {
            TintedIcon(image: Image.system.debt(vm.debt.category), color: vm.item.color, size: 44)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.debt.name)
                    .font(.title2.bold())
                    .foregroundStyle(Color.zazuna.mainText)
                    .accessibilityAddTraits(.isHeader)
                
                Text(vm.dueLine)
                    .font(.subheadline)
                    .foregroundStyle(vm.isOverdue ? Color.zazuna.warning : Color.zazuna.secondaryText)
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var header: some View {
        CostHeader(
            title: vm.leftTitle,
            amount: vm.item.left,
            amountColor: vm.isRepaid ? Color.zazuna.income : Color.zazuna.mainText
        ) {
            caption
        } footer: {
            if let footerText = vm.footerText {
                Text(footerText)
            }
        }
    }
    
    private var caption: some View {
        VStack(spacing: Metrics.blockSpacing) {
            if vm.isRepaid {
                Text(vm.repaidTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.zazuna.income)
                    .fitsOneLine()
                    .capsuleBackground()
            } else if let totalText = vm.item.totalText {
                CostCaption(title: totalText)
            }
            
            if let progress = vm.item.progress {
                ProgressLine(fraction: progress, color: Color.zazuna.share(vm.item.color), height: progressHeight)
                    .padding(.horizontal, Metrics.cardInset)
                    .animation(.zazuna(reduceMotion: reduceMotion), value: progress)
            }
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.payTitle, action: vm.addPayment)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private func section(_ group: DebtPaymentGroup) -> some View {
        Section {
            CardRows(items: group.items) { row($0) }
        } header: {
            TotalSectionHeader(title: group.title, total: group.total)
        }
    }
    
    private func row(_ item: DebtPaymentItem) -> some View {
        Button(action: { vm.open(item) }) {
            DebtPaymentRow(item: item, color: vm.item.color)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item).tint(Color.zazuna.destructive) }
        .contextMenu {
            Button(action: { vm.open(item) }) {
                IconLabel(title: vm.editTitle, image: Image.system.edit)
            }
            
            deleteButton(for: item, role: .destructive)
        }
        .listRowInsets(EdgeInsets())
    }
    
    private func deleteButton(for item: DebtPaymentItem, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.requestDelete(item) }) {
            IconLabel(title: vm.paymentActions.deletion.title, image: Image.system.trash)
        }
    }
    
    private var about: some View {
        Section {
            Button(action: vm.edit) {
                SettingsRow(title: vm.amountTitle, image: Image.system.debt(vm.debt.category), value: vm.amountText)
            }
            .accessibilityHint(vm.titles.edit)
            
            SettingsRow(title: vm.titles.category, image: Image.system.category, value: vm.categoryText)
            SettingsRow(title: vm.dueTitle, image: Image.system.deadline, value: vm.dueText)
            
            if !vm.debt.note.isEmpty {
                SettingsRow(title: vm.noteTitle, image: Image.system.purpose, value: vm.debt.note)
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
            Menu {
                Button(action: vm.edit) {
                    IconLabel(title: vm.titles.edit, image: Image.system.edit)
                }
                
                Button(role: .destructive, action: vm.requestDelete) {
                    IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
                }
            } label: {
                IconLabel(title: vm.titles.menu, image: Image.system.more)
            }
        }
        
        if !vm.isRepaid {
            ToolbarItem(placement: .topBarTrailing) {
                Button(action: vm.addPayment) {
                    IconLabel(title: vm.payTitle, image: Image.system.plus)
                }
                .tint(Color.zazuna.accent)
            }
        }
    }
}
