//
//  AssetEntryDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetEntryDetailView: View {
    @State private var vm: AssetEntryDetailViewModel
    
    init(entry: AssetEntry) {
        _vm = State(initialValue: AssetEntryDetailViewModel(entry: entry))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .onAppear { vm.appeared() }
            .onDisappear { vm.disappeared() }
            .onDayChange { vm.refreshToday() }
            .onChange(of: vm.revision) { vm.reload() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension AssetEntryDetailView {
    private var content: some View {
        List {
            header
            summary
            details
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        DetailHeader(title: vm.title, status: vm.dayText, titleLines: 6) {
            TintedIcon(image: Image.system.entry(vm.category), color: vm.color, size: Metrics.headerIcon)
        }
    }
    
    private var summary: some View {
        DetailSummary(
            money: vm.amount,
            subtitle: vm.kindTitle,
            trailing: vm.convertedText,
            trailingSubtitle: vm.convertedTitle
        ) {}
    }
    
    private var details: some View {
        Section {
            if vm.hasNote {
                SettingsRow(title: vm.titles.category, image: Image.system.category, value: vm.categoryText)
            }
            
            SettingsRow(title: vm.assetTitle, image: Image.system.assets, value: vm.assetName)
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.currencyText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        DetailToolbar(titles: vm.titles, edit: { vm.edit() }, delete: { vm.requestDelete() }) {
            IconButton(title: vm.titles.repeatToday, image: Image.system.repeatSpend, action: { vm.repeatToday() })
        }
    }
}
