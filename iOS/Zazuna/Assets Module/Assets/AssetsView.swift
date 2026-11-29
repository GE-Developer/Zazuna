//
//  AssetsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetsView: View {
    @State private var vm = AssetsViewModel()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .assetAlerts(vm.actions)
            .assetDetails(vm.actions)
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.lastAddedAsset) { vm.revealLastAdded() }
    }
}

// MARK: - Builder
extension AssetsView {
    private var content: some View {
        List {
            header
            
            Section {
                ForEach(vm.items, content: row)
            }
            
            locked
        }
        .compactTopMargin()
        .emptyState(!vm.hasAssets) { emptyState }
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var locked: some View {
        LockedSection(
            kind: .assets,
            items: vm.lockedItems,
            deleteTitle: vm.actions.deletion.title,
            unlock: vm.router.unlock,
            delete: { vm.actions.requestDelete($0.asset) }
        ) {
            AssetRow(item: $0)
        }
    }
    
    private var header: some View {
        Section {
            CostHeader(title: vm.totalTitle, amount: vm.totalAmount, shares: vm.shares, focus: vm.focus) {
                EmptyView()
            } footer: {
                CostFooter(notes: vm.notes)
            }
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(
            title: vm.emptyTitle,
            message: vm.emptyMessage,
            actionTitle: vm.addTitle,
            action: vm.router.addAsset
        )
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.settingsTitle)
        }
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: vm.router.addAsset)
        }
    }
    
    private func row(_ item: AssetItem) -> some View {
        Button(action: { vm.actions.show(item.asset) }) {
            AssetRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item.asset).tint(Color.zazuna.destructive) }
        .contextMenu { menu(for: item.asset) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func menu(for asset: Asset) -> some View {
        Section {
            ForEach(vm.addKinds(for: asset)) { kind in
                Button(action: { vm.addEntry(kind, to: asset) }) {
                    IconLabel(title: vm.addEntryTitle(kind), image: Image.system.entryKind(kind))
                }
            }
        }
        
        Button(action: { vm.router.assetForm = asset }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
        
        deleteButton(for: asset, role: .destructive)
    }
    
    private func deleteButton(for asset: Asset, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.actions.requestDelete(asset) }) {
            IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
        }
    }
}
