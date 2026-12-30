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
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: { vm.router.addGoal() })
    }
    
    @ViewBuilder
    private var active: some View {
        let items = vm.items
        
        if !items.isEmpty {
            Section {
                CardRows(items: items) { activeRow($0) }
            }
        }
    }
    
    private var locked: some View {
        LockedSection(
            kind: .goals,
            items: vm.lockedItems,
            deleteTitle: vm.actions.deletion.title,
            unlock: { vm.router.unlock() },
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
                CardRows(items: items) { completedRow($0) }
            } header: {
                SectionTitle(title: vm.completedTitle)
            }
        }
    }
    
    private func activeRow(_ item: GoalItem) -> some View {
        row(item) {
            menu(for: item)
        }
        .swipeActions(edge: .leading) { moveButton(.deposit, for: item.goal).tint(Color.zazuna.income) }
    }
    
    private func completedRow(_ item: GoalItem) -> some View {
        row(item) {
            IconButton(title: vm.restoreTitle, image: Image.system.restore, action: { animate { vm.actions.restore(item.goal) } })
        }
    }
    
    private func row(_ item: GoalItem, @ViewBuilder menu: () -> some View) -> some View {
        ActionRow(
            deleteTitle: vm.actions.deletion.title,
            open: { vm.actions.show(item.goal) },
            delete: { vm.actions.requestDelete(item.goal) },
            content: { GoalRow(item: item) },
            menu: menu
        )
    }
    
    @ViewBuilder
    private func menu(for item: GoalItem) -> some View {
        Section {
            ForEach(item.savedAmount > 0 ? GoalMoveKind.allCases : [.deposit]) { kind in
                moveButton(kind, for: item.goal)
            }
        }
        
        IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.actions.edit(item.goal) })
        IconButton(title: vm.completeTitle, image: Image.system.complete, action: { animate { vm.actions.complete(item.goal) } })
    }
    
    private func moveButton(_ kind: GoalMoveKind, for goal: Goal) -> some View {
        IconButton(title: kind.actionTitle, image: Image.system.goalMove(kind), action: { vm.add(kind, to: goal) })
    }
}

// MARK: - Logic
extension GoalList {
    private func animate(_ change: () -> Void) {
        withAnimation(.zazuna(reduceMotion: reduceMotion), change)
    }
}
