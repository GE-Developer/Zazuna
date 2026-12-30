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
    
    init(spend: Spend, original: Spend? = nil, marks: Set<AIField> = [], allowsScan: Bool = true, isPrefilled: Bool = false) {
        _vm = State(initialValue: SpendFormViewModel(spend: spend, original: original, marks: marks, allowsScan: allowsScan, isPrefilled: isPrefilled))
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: vm.categoryKind) { vm.spend.categoryID = $0 }
            .onChange(of: vm.spend.categoryID) { vm.selectionChanged() }
            .onChange(of: vm.amount.text) { vm.rebalanceSplit() }
            .onChange(of: vm.spend.currencyCode) {
                vm.currencyChanged()
                vm.rebalanceSplit()
            }
            .onChange(of: vm.splitTexts) { vm.rebalanceSplit() }
            .closeWhenDeleted(vm.isDeleted)
            .onAppear { vm.scanner?.resume() }
            .onDisappear { vm.scanner?.stop() }
    }
}

// MARK: - Builder
extension SpendFormView {
    private var content: some View {
        Form {
            AmountHero(
                titles: vm.titles,
                isIncome: vm.isIncome,
                isCurrencyEnabled: vm.isCurrencyEnabled,
                hint: vm.amountHint,
                amount: $vm.amount,
                currency: $vm.spend.currencyCode,
                focus: $focus
            ) {
                if let scanner = vm.scanner, vm.isScanShown {
                    ReceiptScanButtons(vm: scanner, isFooterShown: !vm.isScanResultShown)
                }
            }
            
            if let scanner = vm.scanner, vm.isScanResultShown {
                ReceiptScanSection(
                    vm: scanner,
                    currencyTitle: vm.titles.currency,
                    dateTitle: vm.titles.date,
                    currencyOptions: vm.currencyOptions,
                    dateOptions: vm.dateOptions,
                    chooseCurrency: { vm.chooseCurrency($0) },
                    chooseDate: { vm.chooseDate($0) },
                    addAsIncome: { vm.moveToIncome() }
                )
            }
            
            category
            
            if vm.isSplitShown {
                split
            }
            
            DateSection(title: vm.titles.date, latest: vm.latestDate, hint: vm.hints.date, date: $vm.spend.day)
            NoteSection(title: vm.titles.note, hint: vm.hints.note, text: $vm.spend.note, focus: $focus)
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.spend.currencyCode,
            save: { vm.save() }
        ) {
            dismiss()
        }
        .receiptScan(vm.scanner)
    }
    
    private var split: some View {
        GoalSplitSection(
            title: vm.titles.setAside,
            goals: vm.splitGoals,
            currency: vm.spend.currencyCode,
            hint: vm.splitHint,
            isWarning: vm.isSplitOver,
            draft: $vm.split,
            focus: $focus,
            select: { vm.selectGoal($0) }
        ) {
            if vm.isEveryTimeShown {
                Toggle(vm.everyTimeTitle, isOn: $vm.isEveryTime)
                    .rowHeight(.field)
            }
        }
    }
    
    private var category: some View {
        CategoryChips(categories: vm.categories, titles: vm.titles, hint: vm.hints.category, selection: $vm.spend.categoryID) {
            vm.isShowingCategories = true
        }
    }
}
