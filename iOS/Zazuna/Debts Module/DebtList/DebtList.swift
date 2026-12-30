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
        if vm.hasDebts {
            sides
            locked
            repaid
        } else {
            emptyState
        }
    }
    
    private var emptyState: some View {
        EmptyStateView(title: vm.emptyTitle, message: vm.emptyMessage, actionTitle: vm.addTitle, action: { vm.router.addDebt() })
    }
    
    private var sides: some View {
        let open = vm.openSides
        
        return ForEach(open, id: \.kind) { side in
            if side.kind != open.first?.kind {
                Section {
                    DebtSideHeader(side: side, isFirst: false)
                        .clearRow(top: Metrics.spaceXL)
                        .cascadeRow()
                }
            }
            
            Section {
                CardRows(items: side.items) { activeRow($0) }
            }
        }
    }
    
    private var locked: some View {
        LockedSection(
            kind: .debts,
            items: vm.lockedItems,
            deleteTitle: vm.actions.deletion.title,
            unlock: { vm.router.unlock() },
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
    
    private func activeRow(_ item: DebtItem) -> some View {
        row(item) {
            payButton(for: item.debt)
            editButton(for: item.debt)
        }
        .swipeActions(edge: .leading) { payButton(for: item.debt).tint(Color.zazuna.income) }
    }
    
    private func repaidRow(_ item: DebtItem) -> some View {
        row(item) {
            editButton(for: item.debt)
        }
    }
    
    private func row(_ item: DebtItem, @ViewBuilder menu: () -> some View) -> some View {
        ActionRow(
            deleteTitle: vm.actions.deletion.title,
            open: { vm.actions.show(item.debt) },
            delete: { vm.actions.requestDelete(item.debt) },
            content: { DebtRow(item: item) },
            menu: menu
        )
    }
    
    private func payButton(for debt: Debt) -> some View {
        IconButton(title: vm.payTitle, image: Image.system.repayment, action: { vm.actions.addRepayment(to: debt) })
    }
    
    private func editButton(for debt: Debt) -> some View {
        IconButton(title: vm.titles.edit, image: Image.system.edit, action: { vm.actions.edit(debt) })
    }
}
