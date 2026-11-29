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
            month(vm.days)
        } else {
            found(vm.found(query))
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(
            title: vm.emptyTitle,
            message: vm.emptyMessage,
            actionTitle: vm.addTitle,
            action: vm.add
        )
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var noResults: some View {
        EmptyStateView(image: Image.system.search, title: vm.noResultsTitle, message: vm.noResultsMessage)
            .listRowBackground(Color.zazuna.clear)
    }
    
    private var emptyMonth: some View {
        Text(vm.emptyMonthText)
            .foregroundStyle(Color.zazuna.secondaryText)
            .frame(maxWidth: .infinity)
            .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private func month(_ days: [SpendDay]) -> some View {
        if days.isEmpty {
            emptyMonth
        } else {
            ForEach(days, content: section)
        }
    }
    
    @ViewBuilder
    private func found(_ days: [SpendDay]) -> some View {
        if days.isEmpty {
            noResults
        } else {
            ForEach(days, content: section)
        }
    }
    
    private func section(_ day: SpendDay) -> some View {
        Section {
            ForEach(day.items, content: row)
        } header: {
            TotalSectionHeader(title: day.title, total: day.total)
        }
    }
    
    private func row(_ item: SpendItem) -> some View {
        Button(action: { vm.actions.show(item) }) {
            SpendRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item).tint(Color.zazuna.destructive) }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            if item.canRepeat {
                repeatButton(for: item).tint(Color.zazuna.info)
            }
        }
        .contextMenu { menu(for: item) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func menu(for item: SpendItem) -> some View {
        Button(action: { vm.edit(item) }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
        
        if item.canRepeat {
            repeatButton(for: item)
        }
        
        deleteButton(for: item, role: .destructive)
    }
    
    private func repeatButton(for item: SpendItem) -> some View {
        Button(action: { repeatToday(item) }) {
            IconLabel(title: vm.repeatTitle, image: Image.system.repeatSpend)
        }
    }
    
    private func deleteButton(for item: SpendItem, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.actions.requestDelete(item) }) {
            IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
        }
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
