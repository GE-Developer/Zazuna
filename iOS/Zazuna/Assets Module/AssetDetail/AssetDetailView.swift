//
//  AssetDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetDetailView: View {
    @State private var vm: AssetDetailViewModel
    
    init(asset: Asset) {
        _vm = State(initialValue: AssetDetailViewModel(asset: asset))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .assetAlerts(vm.actions)
            .entryAlerts(vm.entryActions)
            .entryDetails(vm.entryActions)
            .closeWhenDeleted(vm.isDeleted)
            .onAppear(perform: vm.appeared)
            .onDisappear(perform: vm.disappeared)
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.showsTiles) { vm.keepKindFilter() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.focus.id) { vm.focusChanged() }
            .onChange(of: vm.lastSaved) { vm.revealLastSaved() }
    }
}

// MARK: - Builder
extension AssetDetailView {
    private var content: some View {
        List {
            Section {
                assetLine
                ledger
            }
            
            if vm.hasEntries {
                LedgerJournal(vm: vm)
            }
            
            about
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var assetLine: some View {
        HStack(spacing: Metrics.iconSpacing) {
            AssetIconView(icon: vm.asset.icon, color: .asset(vm.asset.category), size: 44)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.asset.name)
                    .font(.title2.bold())
                    .foregroundStyle(Color.zazuna.mainText)
                    .accessibilityAddTraits(.isHeader)
                Group {
                    Text(vm.categoryTitle)
                    MoneyLabel(money: vm.amount)
                        .fontDesign(.monospaced)
                }
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private var ledger: some View {
        if vm.hasEntries {
            LedgerHeader(vm: vm)
        } else {
            emptyState
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage) {
            AddCircleMenu(title: vm.addTitle) {
                LedgerAddMenu(vm: vm)
            }
        }
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var about: some View {
        Section {
            Button(action: vm.edit) {
                SettingsRow(title: vm.amountTitle, image: Image.system.asset(vm.asset.icon), money: vm.amount)
            }
            .accessibilityHint(vm.titles.edit)
            
            if let convertedText = vm.convertedText {
                SettingsRow(title: vm.titles.converted, image: Image.system.recurring, value: convertedText)
            }
            
            if !vm.noteText.isEmpty {
                SettingsRow(title: vm.noteTitle, image: Image.system.purpose, value: vm.noteText)
            }
            
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.currencyText)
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
        
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                LedgerAddMenu(vm: vm)
            } label: {
                IconLabel(title: vm.addTitle, image: Image.system.plus)
            }
            .tint(Color.zazuna.accent)
        }
    }
}
