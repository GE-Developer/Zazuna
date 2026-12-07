//
//  DebtList.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DebtList: View {
    let vm: DebtListViewModel
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension DebtList {
    @ViewBuilder
    private var content: some View {
        if !vm.hasDebts {
            emptyState
        } else {
            active
            locked
            repaid
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: vm.router.addDebt)
            .listRowBackground(Color.zazuna.clear)
    }
    
    @ViewBuilder
    private var active: some View {
        let items = vm.items
        
        if !items.isEmpty {
            Section {
                CardRows(items: items) { row($0) }
            }
        }
    }
    
    private var locked: some View {
        LockedSection(
            kind: .debts,
            items: vm.lockedItems,
            deleteTitle: vm.actions.deletion.title,
            unlock: vm.router.unlock,
            delete: { vm.actions.requestDelete($0.debt) }
        ) {
            DebtRow(item: $0)
        }
    }
    
    @ViewBuilder
    private var repaid: some View {
        let items = vm.repaidItems
        
        if !items.isEmpty {
            Section {
                CardRows(items: items) { repaidRow($0) }
            } header: {
                SectionTitle(title: vm.repaidTitle)
            }
        }
    }
    
    private func row(_ item: DebtItem) -> some View {
        Button(action: { vm.actions.show(item.debt) }) {
            DebtRow(item: item)
                .rowPadding()
        }
        .swipeActions(edge: .leading) { payButton(for: item.debt).tint(Color.zazuna.income) }
        .swipeActions { deleteButton(for: item.debt).tint(Color.zazuna.destructive) }
        .contextMenu {
            payButton(for: item.debt)
            editButton(for: item.debt)
            deleteButton(for: item.debt, role: .destructive)
        }
        .listRowInsets(EdgeInsets())
    }
    
    private func repaidRow(_ item: DebtItem) -> some View {
        Button(action: { vm.actions.show(item.debt) }) {
            DebtRow(item: item)
                .rowPadding()
        }
        .swipeActions { deleteButton(for: item.debt).tint(Color.zazuna.destructive) }
        .contextMenu {
            editButton(for: item.debt)
            deleteButton(for: item.debt, role: .destructive)
        }
        .listRowInsets(EdgeInsets())
    }
    
    private func payButton(for debt: Debt) -> some View {
        Button(action: { vm.actions.addRepayment(to: debt) }) {
            IconLabel(title: vm.payTitle, image: Image.system.repayment)
        }
    }
    
    private func editButton(for debt: Debt) -> some View {
        Button(action: { vm.actions.edit(debt) }) {
            IconLabel(title: vm.editTitle, image: Image.system.edit)
        }
    }
    
    private func deleteButton(for debt: Debt, role: ButtonRole? = nil) -> some View {
        Button(role: role, action: { vm.actions.requestDelete(debt) }) {
            IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
        }
    }
}
