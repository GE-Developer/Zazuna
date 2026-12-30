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
            .actionAlerts(vm.actions)
            .actionAlerts(vm.entryActions)
            .entryDetails(vm.entryActions)
            .closeWhenDeleted(vm.isDeleted)
            .onAppear { vm.appeared() }
            .onDisappear { vm.disappeared() }
            .onDayChange { vm.refreshToday() }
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
        DetailTitleLine(title: vm.asset.name, image: Image.system.asset(vm.asset.icon), color: .asset(vm.asset.category)) {
            Text(vm.categoryTitle)
            MoneyLabel(money: vm.amount)
                .monospacedDigit()
        }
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
                addItems
            }
        }
        .listRowSeparator(.hidden)
    }
    
    private var about: some View {
        Section {
            Button(action: { vm.edit() }) {
                SettingsRow(title: vm.amountTitle, image: Image.system.asset(vm.asset.icon), money: vm.amount)
            }
            .accessibilityHint(vm.titles.edit)
            
            if let convertedText = vm.convertedText {
                SettingsRow(title: vm.titles.converted, image: Image.system.recurring, value: convertedText)
            }
            
            if !vm.noteText.isEmpty {
                SettingsRow(title: vm.titles.note, image: Image.system.purpose, value: vm.noteText)
            }
            
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.currencyText)
            SettingsRow(title: vm.addedTitle, image: Image.system.calendar, value: vm.addedText)
        } header: {
            SectionTitle(title: vm.aboutTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var addItems: some View {
        ForEach(vm.addKinds) { kind in
            IconButton(title: vm.title(of: kind), image: Image.system.entryKind(kind), action: { vm.add(kind) })
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MoreMenu(titles: vm.titles, delete: { vm.requestDelete() }) {
                IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.edit() })
            }
        }
        
        ToolbarItem(placement: .topBarTrailing) {
            AddMenu(title: vm.addTitle) {
                addItems
            }
            .tint(Color.zazuna.accent)
        }
    }
}
