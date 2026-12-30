//
//  AssetsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AssetsView: View {
    @State private var vm = AssetsViewModel()
    @State private var cascade = CascadeClock()
    
    var body: some View {
        content
            .rootTitle(vm.title)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .actionAlerts(vm.debts.actions)
            .assetDetails(vm.actions)
            .debtDetails(vm.debts.actions)
            .onDayChange { vm.refreshToday() }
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
            ControlSection {
                SegmentedPicker(title: vm.titles.segment, values: AssetsSegment.allCases, selection: $vm.segment, label: { $0.title })
            } content: {
                header
            }
            
            switch vm.segment {
            case .assets: assets
            case .debts: DebtList(vm: vm.debts)
            }
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
        .cascade(cascade, key: vm.segment)
    }
    
    @ViewBuilder
    private var header: some View {
        switch vm.segment {
        case .assets: assetsHeader
        case .debts:
            if let side = vm.debts.openSides.first {
                DebtSideHeader(side: side)
            }
        }
    }
    
    @ViewBuilder
    private var assetsHeader: some View {
        if let header = vm.header {
            CostHeader(
                title: header.title,
                amount: header.amount,
                shares: header.shares,
                focus: header.focus
            ) {
                EmptyView()
            } footer: {
                CostFooter(notes: header.notes)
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
            unlock: { vm.router.unlock() },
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
            action: { vm.router.addAsset() }
        )
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            SettingsButton(title: vm.titles.settings)
        }
        
        ToolbarItem(placement: .primaryAction) {
            AddButton(title: vm.addTitle, action: { vm.add() })
        }
    }
    
    private func row(_ item: AssetItem) -> some View {
        ActionRow(
            deleteTitle: vm.actions.deletion.title,
            open: { vm.actions.show(item.asset) },
            delete: { vm.actions.requestDelete(item.asset) }
        ) {
            AssetRow(item: item)
        } menu: {
            menu(for: item.asset)
        }
    }
    
    @ViewBuilder
    private func menu(for asset: Asset) -> some View {
        Section {
            ForEach(vm.addKinds(for: asset)) { kind in
                IconButton(title: vm.addEntryTitle(kind), image: Image.system.entryKind(kind), action: { vm.addEntry(kind, to: asset) })
            }
        }
        
        IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.actions.edit(asset) })
    }
}
