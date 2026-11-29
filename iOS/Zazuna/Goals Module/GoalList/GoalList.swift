//
//  GoalList.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct GoalList: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    let vm: GoalListViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension GoalList {
    @ViewBuilder
    private var content: some View {
        if !vm.hasGoals {
            emptyState
        } else {
            active
            locked
            completed
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: vm.router.addGoal)
            .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private var active: some View {
        let items = vm.items
        
        if !items.isEmpty {
            Section {
                ForEach(items, content: row)
            }
        }
    }
    
    private var locked: some View {
        LockedSection(
            kind: .goals,
            items: vm.lockedItems,
            deleteTitle: vm.actions.deletion.title,
            unlock: vm.router.unlock,
            delete: { vm.actions.requestDelete($0.goal) }
        ) {
            GoalRow(item: $0)
        }
    }
    
    @ViewBuilder
    private var completed: some View {
        let items = vm.completedItems
        
        if !items.isEmpty {
            Section {
                ForEach(items, content: completedRow)
            } header: {
                SectionTitle(title: vm.completedTitle)
            }
        }
    }
    
    private func row(_ item: GoalItem) -> some View {
        Button(action: { vm.actions.show(item.goal) }) {
            GoalRow(item: item)
                .rowPadding()
        }
        .swipeActions(edge: .leading) { moveButton(.deposit, for: item.goal).tint(Color.zazuna.income) }
        .swipeActions { deleteButton(for: item.goal).tint(Color.zazuna.destructive) }
        .contextMenu { menu(for: item) }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func completedRow(_ item: GoalItem) -> some View {
        Button(action: { vm.actions.show(item.goal) }) {
            GoalRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item.goal).tint(Color.zazuna.destructive) }
        .contextMenu {
            restoreButton(for: item.goal)
            deleteButton(for: item.goal, role: .destructive)
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func menu(for item: GoalItem) -> some View {
        Section {
            ForEach(item.savedAmount > 0 ? GoalMoveKind.allCases : [.deposit]) { kind in
                moveButton(kind, for: item.goal)
            }
        }
        
        Button(action: { vm.actions.edit(item.goal) }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
        
        Button(action: { animate { vm.actions.complete(item.goal) } }) {
            IconLabel(title: vm.completeTitle, image: Image.system.complete)
        }
        
        deleteButton(for: item.goal, role: .destructive)
    }
    
    private func moveButton(_ kind: GoalMoveKind, for goal: Goal) -> some View {
        Button(action: { vm.add(kind, to: goal) }) {
            IconLabel(title: kind.actionTitle, image: Image.system.goalMove(kind))
        }
    }
    
    private func restoreButton(for goal: Goal) -> some View {
        Button(action: { animate { vm.actions.restore(goal) } }) {
            IconLabel(title: vm.restoreTitle, image: Image.system.restore)
        }
    }
    
    private func deleteButton(for goal: Goal, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.actions.requestDelete(goal) }) {
            IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
        }
    }
}

// MARK: - Logic
extension GoalList {
    private func animate(_ change: () -> Void) {
        withAnimation(.zazuna(reduceMotion: reduceMotion), change)
    }
}
