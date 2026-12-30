//
//  SpendJournal.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SpendJournal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let vm: SpendJournalViewModel
    let query: String
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension SpendJournal {
    @ViewBuilder
    private var content: some View {
        if !vm.hasSpends {
            emptyState
        } else if query.isEmpty {
            daySections(vm.days, empty: emptyMonth)
        } else {
            daySections(vm.foundDays, empty: noResults)
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(
            title: vm.emptyTitle,
            message: vm.emptyMessage,
            actionTitle: vm.addTitle,
            action: { vm.add() }
        )
    }
    
    @ViewBuilder
    private var noResults: some View {
        if vm.showsNoResults {
            EmptyStateView(image: Image.system.search, title: vm.titles.noResults, message: vm.noResultsMessage)
        }
    }
    
    private var emptyMonth: some View {
        Text(vm.emptyMonthText)
            .foregroundStyle(Color.zazuna.secondaryText)
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private func daySections(_ days: [TotalGroup<SpendItem>], empty: some View) -> some View {
        if days.isEmpty {
            empty
        } else {
            ForEach(days) { day in
                TotalSection(group: day) { row($0) }
            }
        }
    }
    
    private func row(_ item: SpendItem) -> some View {
        ActionRow(
            deleteTitle: vm.actions.deletion.title,
            open: { vm.actions.show(item) },
            delete: { vm.actions.requestDelete(item) }
        ) {
            SpendRow(item: item)
        } menu: {
            IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.edit(item) })
            
            if item.canRepeat {
                repeatButton(for: item)
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            if item.canRepeat {
                repeatButton(for: item).tint(Color.zazuna.info)
            }
        }
    }
    
    private func repeatButton(for item: SpendItem) -> some View {
        IconButton(title: vm.titles.repeatToday, image: Image.system.repeatSpend, action: { repeatToday(item) })
    }
}

// MARK: - Logic
extension SpendJournal {
    private func repeatToday(_ item: SpendItem) {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) {
            vm.repeatToday(item)
        }
    }
}
