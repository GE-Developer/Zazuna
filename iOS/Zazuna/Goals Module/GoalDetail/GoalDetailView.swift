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
    
    private let progressHeight: CGFloat = 8
    
    init(goal: Goal) {
        _vm = State(initialValue: GoalDetailViewModel(goal: goal))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .goalAlerts(vm.actions)
            .goalMoveAlerts(vm.moveActions)
            .spendDetails(vm.spendActions)
            .closeWhenDeleted(vm.isDeleted)
            .onDayChange(perform: vm.refreshToday)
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
                ForEach(vm.groups, content: section)
            }
            
            about
        }
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var goalLine: some View {
        HStack(spacing: Metrics.iconSpacing) {
            TintedIcon(image: Image.system.goal(vm.goal.icon), color: vm.item.color, size: 44)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(vm.goal.name)
                    .font(.title2.bold())
                    .foregroundStyle(Color.zazuna.mainText)
                    .accessibilityAddTraits(.isHeader)
                
                if let deadlineLine = vm.deadlineLine {
                    Text(deadlineLine)
                        .font(.subheadline)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
            .multilineTextAlignment(.leading)
            
            Spacer(minLength: 0)
        }
        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var header: some View {
        CostHeader(
            title: vm.savedTitle,
            amount: vm.item.saved,
            amountColor: vm.isReached ? Color.zazuna.income : Color.zazuna.mainText
        ) {
            caption
        } footer: {
            VStack(spacing: 4) {
                if let footerText = vm.footerText {
                    Text(footerText)
                }
                
                if let excludedText = vm.excludedText {
                    Text(excludedText)
                }
            }
        }
    }
    
    private var caption: some View {
        VStack(spacing: Metrics.blockSpacing) {
            if vm.isReached {
                Text(vm.doneTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.zazuna.income)
                    .fitsOneLine()
                    .capsuleBackground()
            } else if let targetText = vm.item.targetText {
                CostCaption(title: targetText)
            }
            
            if let progress = vm.item.progress {
                ProgressLine(
                    fraction: progress,
                    color: vm.isReached ? Color.zazuna.income : Color.zazuna.share(vm.item.color),
                    height: progressHeight
                )
                .padding(.horizontal, Metrics.cardInset)
                .animation(.zazuna(reduceMotion: reduceMotion), value: progress)
            }
        }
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
        .listRowBackground(Color.zazuna.clear)
    }
    
    private var reachedActions: some View {
        Section {
            Button(action: { animate(vm.complete) }) {
                SettingsRow(title: vm.completeTitle, image: Image.system.complete)
            }
            
            Button(action: vm.edit) {
                SettingsRow(title: vm.keepSavingTitle, image: Image.system.keepSaving)
            }
        } footer: {
            FormHint(text: vm.completeHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func section(_ group: GoalMoveGroup) -> some View {
        Section {
            ForEach(group.items, content: row)
        } header: {
            TotalSectionHeader(title: group.title, total: group.total)
        }
    }
    
    private func row(_ item: GoalMoveItem) -> some View {
        Button(action: { vm.open(item) }) {
            GoalMoveRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item).tint(Color.zazuna.destructive) }
        .contextMenu {
            Button(action: { vm.open(item) }) {
                IconLabel(title: vm.openTitle(of: item), image: item.income == nil ? Image.system.edit : Image.system.income)
            }
            
            deleteButton(for: item, role: .destructive)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func deleteButton(for item: GoalMoveItem, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.requestDelete(item) }) {
            IconLabel(title: vm.deleteTitle(of: item), image: Image.system.trash)
        }
    }
    
    private var about: some View {
        Section {
            Button(action: vm.edit) {
                SettingsRow(title: vm.targetTitle, image: Image.system.goals, value: vm.targetText)
            }
            .accessibilityHint(vm.titles.edit)
            
            SettingsRow(title: vm.deadlineTitle, image: Image.system.deadline, value: vm.deadlineText)
            
            if !vm.goal.note.isEmpty {
                SettingsRow(title: vm.noteTitle, image: Image.system.purpose, value: vm.goal.note)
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
            Button(action: { vm.add(kind) }) {
                IconLabel(title: kind.actionTitle, image: Image.system.goalMove(kind))
            }
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button(action: vm.edit) {
                    IconLabel(title: vm.titles.edit, image: Image.system.edit)
                }
                
                if vm.isCompleted {
                    Button(action: { animate(vm.restore) }) {
                        IconLabel(title: vm.restoreTitle, image: Image.system.restore)
                    }
                } else {
                    Button(action: { animate(vm.complete) }) {
                        IconLabel(title: vm.completeTitle, image: Image.system.complete)
                    }
                }
                
                Button(role: .destructive, action: vm.requestDelete) {
                    IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
                }
            } label: {
                IconLabel(title: vm.titles.menu, image: Image.system.more)
            }
        }
        
        if !vm.isCompleted {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    addMenu
                } label: {
                    IconLabel(title: vm.addTitle, image: Image.system.plus)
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
