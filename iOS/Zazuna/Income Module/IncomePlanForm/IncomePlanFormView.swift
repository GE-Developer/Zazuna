//
//  IncomePlanFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IncomePlanFormView: View {
    @Environment(\.dismiss) private var dismiss
    
    @State private var vm: IncomePlanFormViewModel
    
    @FocusState private var focus: InputField?
    
    init(plan: IncomePlan) {
        _vm = State(initialValue: IncomePlanFormViewModel(plan: plan))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .incomePlanAlerts(vm.actions)
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: .income) { vm.plan.categoryID = $0 }
            .onChange(of: vm.plan.categoryID) { vm.selectionChanged() }
            .onChange(of: vm.amount.text) { vm.rebalanceSplit() }
            .onChange(of: vm.plan.currencyCode) { vm.rebalanceSplit() }
            .onChange(of: vm.splitTexts) { vm.rebalanceSplit() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension IncomePlanFormView {
    private var content: some View {
        Form {
            PreviewSection {
                IncomePlanRow(item: vm.previewItem)
            }
            
            name
            AmountSection(
                titles: vm.titles,
                isIncome: true,
                hint: vm.amountHint,
                amount: $vm.amount,
                currency: $vm.plan.currencyCode,
                focus: $focus
            )
            
            if vm.isSplitShown {
                GoalSplitSection(
                    title: vm.splitTitle,
                    goals: vm.splitGoals,
                    currency: vm.plan.currencyCode,
                    hint: vm.splitHint,
                    isWarning: vm.isSplitOver,
                    draft: $vm.split,
                    focus: $focus,
                    select: vm.selectGoal
                )
            }
            
            category
            schedule
            NoteSection(title: vm.titles.note, text: $vm.plan.note, focus: $focus) {}
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(focus: $focus, titles: vm.titles, canSave: vm.canSave, hasChanges: vm.hasChanges, save: vm.save) { dismiss() }
    }
    
    private var name: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.plan.name, focus: $focus)
        } footer: {
            FormHint(text: vm.nameHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private var category: some View {
        CategoryChips(categories: vm.categories, titles: vm.titles, selection: $vm.plan.categoryID) {
            vm.isShowingCategories = true
        }
    }
    
    private var schedule: some View {
        Section {
            DatePicker(vm.firstDateTitle, selection: $vm.plan.firstDate, displayedComponents: .date)
                .rowHeight(.field)
            FormPicker(title: vm.titles.cycle, values: BillingCycle.allCases, selection: $vm.plan.cycle, label: \.title)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
}
