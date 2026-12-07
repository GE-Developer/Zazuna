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
            .debtAlerts(vm.debts.actions)
            .assetDetails(vm.actions)
            .debtDetails(vm.debts.actions)
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.segment) { vm.segmentChanged() }
            .onChange(of: vm.shares) { vm.keepFocus() }
            .onChange(of: vm.debts.shares) { vm.keepFocus() }
            .onChange(of: vm.lastAddedAsset) { vm.revealLastAdded() }
            .onChange(of: vm.debts.lastAddedDebt) { vm.debts.revealLastAdded() }
    }
}

// MARK: - Builder
extension AssetsView {
    private var content: some View {
        List {
            Section {
                segmentPicker
                header
            }
            
            switch vm.segment {
            case .assets: assets
            case .debts: DebtList(vm: vm.debts)
            }
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var segmentPicker: some View {
        SegmentedPicker(
            title: vm.segmentTitle,
            values: AssetsSegment.allCases,
            selection: $vm.segment,
            label: \.title
        )
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private var header: some View {
        if vm.isHeaderShown {
            CostHeader(
                title: vm.headerTitle,
                amount: vm.headerAmount,
                shares: vm.headerShares,
                focus: vm.headerFocus,
                topInset: Metrics.segmentGap
            ) {
                EmptyView()
            } footer: {
                CostFooter(notes: vm.headerNotes) {
                    if let needText = vm.needText {
                        Text(needText)
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private var assets: some View {
        if vm.hasAssets {
            Section {
                CardRows(items: vm.items) { row($0) }
            }
        } else {
            emptyState
        }
        
        locked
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
    
    private var emptyState: some View {
        EmptyStateView(
            title: vm.emptyTitle,
            message: vm.emptyMessage,
            actionTitle: vm.addTitle,
            action: vm.router.addAsset
        )
        .listRowBackground(Color.zazuna.clear)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.settingsTitle)
        }
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: vm.add)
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
