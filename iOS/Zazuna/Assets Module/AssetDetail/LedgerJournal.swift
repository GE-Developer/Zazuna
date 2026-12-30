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
            ForEach(groups) { group in
                TotalSection(group: group) { row($0) }
            }
        }
    }
    
    private var emptyPeriod: some View {
        Text(vm.emptyPeriodText)
            .foregroundStyle(Color.zazuna.secondaryText)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private func row(_ item: LedgerItem) -> some View {
        ActionRow(
            deleteTitle: vm.entryActions.deletion.title,
            open: { vm.entryActions.show(item) },
            delete: { vm.entryActions.requestDelete(item) }
        ) {
            LedgerRow(item: item)
        } menu: {
            IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.edit(item) })
            repeatButton(for: item)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) { repeatButton(for: item).tint(Color.zazuna.info) }
    }
    
    private func repeatButton(for item: LedgerItem) -> some View {
        IconButton(title: vm.titles.repeatToday, image: Image.system.repeatSpend, action: { repeatToday(item) })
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
