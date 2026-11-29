//
//  SpendFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SpendFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: SpendFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(spend: Spend) {
        _vm = State(initialValue: SpendFormViewModel(spend: spend))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .spendAlerts(vm.actions)
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: vm.categoryKind) { vm.spend.categoryID = $0 }
            .onChange(of: vm.spend.categoryID) { vm.selectionChanged() }
            .onChange(of: vm.amount.text) { vm.rebalanceSplit() }
            .onChange(of: vm.spend.currencyCode) { vm.rebalanceSplit() }
            .onChange(of: vm.splitTexts) { vm.rebalanceSplit() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension SpendFormView {
    private var content: some View {
        Form {
            PreviewSection {
                SpendRow(item: vm.previewItem)
            }
            
            AmountSection(
                titles: vm.titles,
                isIncome: vm.isIncome,
                hint: vm.receiptHint,
                amount: $vm.amount,
                currency: $vm.spend.currencyCode,
                focus: $focus
            )
            
            if vm.isSplitShown {
                split
            }
            
            category
            date
            NoteSection(title: vm.titles.note, text: $vm.spend.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var split: some View {
        GoalSplitSection(
            title: vm.splitTitle,
            goals: vm.splitGoals,
            currency: vm.spend.currencyCode,
            hint: vm.splitHint,
            isWarning: vm.isSplitOver,
            draft: $vm.split,
            focus: $focus,
            select: vm.selectGoal
        ) {
            if vm.isEveryTimeShown {
                Toggle(vm.everyTimeTitle, isOn: $vm.isEveryTime)
                    .rowHeight(.field)
            }
        }
    }
    
    private var category: some View {
        CategoryChips(categories: vm.categories, titles: vm.titles, hint: vm.similarHint, selection: $vm.spend.categoryID) {
            vm.isShowingCategories = true
        }
    }
    
    private var date: some View {
        Section {
            DatePicker(vm.titles.date, selection: $vm.spend.day, in: ...vm.latestDate, displayedComponents: .date)
                .rowHeight(.field)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
