//
//  GoalDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: GoalDetailViewModel
    
    init(goal: Goal) {
        _vm = State(initialValue: GoalDetailViewModel(goal: goal))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .actionAlerts(vm.actions)
            .actionAlerts(vm.moveActions)
            .spendDetails(vm.spendActions)
            .closeWhenDeleted(vm.isDeleted)
            .onDayChange { vm.refreshToday() }
    }
}

// MARK: - Builder
extension GoalDetailView {
    private var content: some View {
        List {
            Section {
                goalLine
                
                if vm.hasMoves {
                    header
                } else {
                    emptyState
                }
            }
            
            if vm.isReached {
                reachedActions
            }
            
            if vm.hasMoves {
                ForEach(vm.groups) { group in
                    TotalSection(group: group) { row($0) }
                }
            }
            
            about
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var goalLine: some View {
        DetailTitleLine(title: vm.goal.name, image: Image.system.goal(vm.goal.icon), color: vm.item.color) {
            if let deadlineLine = vm.deadlineLine {
                Text(deadlineLine)
            }
        }
    }
    
    private var header: some View {
        CostHeader(
            title: vm.savedTitle,
            amount: vm.item.saved,
            amountColor: vm.isReached ? Color.zazuna.income : Color.zazuna.mainText,
            hasFooter: vm.footerText != nil || vm.excludedText != nil
        ) {
            caption
        } footer: {
            VStack(spacing: Metrics.spaceXS) {
                if let footerText = vm.footerText {
                    Text(footerText)
                }
                
                if let excludedText = vm.excludedText {
                    Text(excludedText)
                }
            }
        }
        .clearRow(top: Metrics.spaceL)
    }
    
    private var caption: some View {
        ProgressCaption(
            doneTitle: vm.reachedTitle,
            caption: vm.item.targetText,
            progress: vm.item.progress,
            color: vm.isReached ? Color.zazuna.income : Color.zazuna.share(vm.item.color)
        )
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage) {
            if !vm.isCompleted {
                AddCircleMenu(title: vm.addTitle) {
                    addMenu
                }
            }
        }
        .listRowSeparator(.hidden)
    }
    
    private var reachedActions: some View {
        Section {
            Button(action: { animate { vm.complete() } }) {
                SettingsRow(title: vm.completeTitle, image: Image.system.complete)
            }
            
            Button(action: { vm.edit() }) {
                SettingsRow(title: vm.keepSavingTitle, image: Image.system.keepSaving)
            }
        } footer: {
            FormHint(text: vm.completeHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func row(_ item: GoalMoveItem) -> some View {
        ActionRow(deleteTitle: vm.deleteTitle(of: item), open: { vm.open(item) }, delete: { vm.requestDelete(item) }) {
            GoalMoveRow(item: item)
        } menu: {
            IconButton(
                title: vm.openTitle(of: item),
                image: item.income == nil ? Image.system.edit : Image.system.income,
                action: { vm.open(item) }
            )
        }
    }
    
    private var about: some View {
        Section {
            Button(action: { vm.edit() }) {
                SettingsRow(title: vm.targetTitle, image: Image.system.goals, value: vm.targetText)
            }
            .accessibilityHint(vm.titles.edit)
            
            SettingsRow(title: vm.deadlineTitle, image: Image.system.deadline, value: vm.deadlineText)
            
            if !vm.goal.note.isEmpty {
                SettingsRow(title: vm.titles.note, image: Image.system.purpose, value: vm.goal.note)
            }
            
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.goal.currencyCode)
            SettingsRow(title: vm.addedTitle, image: Image.system.calendar, value: vm.addedText)
        } header: {
            SectionTitle(title: vm.aboutTitle)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var addMenu: some View {
        ForEach(vm.moveKinds) { kind in
            IconButton(title: kind.actionTitle, image: Image.system.goalMove(kind), action: { vm.add(kind) })
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            MoreMenu(titles: vm.titles, delete: { vm.requestDelete() }) {
                IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.edit() })
                
                if vm.isCompleted {
                    IconButton(title: vm.restoreTitle, image: Image.system.restore, action: { animate { vm.restore() } })
                } else {
                    IconButton(title: vm.completeTitle, image: Image.system.complete, action: { animate { vm.complete() } })
                }
            }
        }
        
        if !vm.isCompleted {
            ToolbarItem(placement: .topBarTrailing) {
                AddMenu(title: vm.addTitle) {
                    addMenu
                }
                .tint(Color.zazuna.accent)
            }
        }
    }
}

// MARK: - Logic
extension GoalDetailView {
    private func animate(_ change: () -> Void) {
        withAnimation(.zazuna(reduceMotion: reduceMotion), change)
    }
}
