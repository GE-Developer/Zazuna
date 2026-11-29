//
//  LedgerJournal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LedgerJournal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let vm: AssetDetailViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension LedgerJournal {
    @ViewBuilder
    private var content: some View {
        let groups = vm.groups
        
        if groups.isEmpty {
            emptyPeriod
        } else {
            ForEach(groups, content: section)
        }
    }
    
    private var emptyPeriod: some View {
        Text(vm.emptyPeriodText)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private func section(_ group: LedgerGroup) -> some View {
        Section {
            ForEach(group.items, content: row)
        } header: {
            TotalSectionHeader(title: group.title, total: group.total)
        }
    }
    
    private func row(_ item: LedgerItem) -> some View {
        Button(action: { vm.entryActions.show(item) }) {
            LedgerRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item).tint(Color.zazuna.destructive) }
        .swipeActions(edge: .leading, allowsFullSwipe: false) { repeatButton(for: item).tint(Color.zazuna.info) }
        .contextMenu { menu(for: item) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func menu(for item: LedgerItem) -> some View {
        Button(action: { vm.edit(item) }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
        
        repeatButton(for: item)
        deleteButton(for: item, role: .destructive)
    }
    
    private func repeatButton(for item: LedgerItem) -> some View {
        Button(action: { repeatToday(item) }) {
            IconLabel(title: vm.repeatTitle, image: Image.system.repeatSpend)
        }
    }
    
    private func deleteButton(for item: LedgerItem, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.entryActions.requestDelete(item) }) {
            IconLabel(title: vm.entryActions.deletion.title, image: Image.system.trash)
        }
    }
}

// MARK: - Logic
extension LedgerJournal {
    private func repeatToday(_ item: LedgerItem) {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            vm.repeatToday(item)
        }
    }
}
