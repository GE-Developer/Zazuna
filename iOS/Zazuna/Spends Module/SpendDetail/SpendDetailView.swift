//
//  SpendDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SpendDetailView: View {
    @State private var vm: SpendDetailViewModel
    
    init(spend: Spend) {
        _vm = State(initialValue: SpendDetailViewModel(spend: spend))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .spendAlerts(vm.actions)
            .incomePlanDetails(vm.planActions)
            .goalDetails(vm.goalActions)
            .onDayChange(perform: vm.refreshToday)
            .onChange(of: vm.revision) { vm.reload() }
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension SpendDetailView {
    private var content: some View {
        List {
            header
            summary
            details
            goals
        }
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        DetailHeader(title: vm.title, status: vm.dayText, titleLines: 6) {
            TintedIcon(image: Image.system.category(vm.category), color: vm.color, size: 72)
        }
    }
    
    private var summary: some View {
        DetailSummary(
            money: vm.amount,
            subtitle: vm.amountTitle,
            trailing: vm.convertedText,
            trailingSubtitle: vm.titles.converted
        ) {}
    }
    
    private var details: some View {
        Section {
            if vm.hasNote {
                SettingsRow(title: vm.titles.category, image: Image.system.category, value: vm.categoryText)
            }
            
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.currencyText)
            
            if let plan = vm.plan {
                planButton(plan)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var goals: some View {
        let parts = vm.goalParts
        
        if !parts.isEmpty {
            Section {
                ForEach(parts, content: goalButton)
            } header: {
                SectionTitle(title: vm.goalsTitle)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    private func goalButton(_ part: GoalPartItem) -> some View {
        Button(action: { vm.goalActions.show(part.goal) }) {
            HStack(spacing: 8) {
                SettingsRow(title: part.goal.name, image: Image.system.goal(part.goal.icon), money: part.amount)
                Image.system.chevron
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .accessibilityHidden(true)
            }
        }
    }
    
    private func planButton(_ plan: IncomePlan) -> some View {
        Button(action: vm.showPlan) {
            HStack(spacing: 8) {
                SettingsRow(title: vm.planTitle, image: Image.system.recurring, value: plan.name)
                Image.system.chevron
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .accessibilityHidden(true)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        DetailToolbar(editTitle: vm.titles.edit, menuTitle: vm.titles.menu, edit: vm.edit) {
            if vm.canRepeat {
                Button(action: vm.repeatToday) {
                    IconLabel(title: vm.repeatTitle, image: Image.system.repeatSpend)
                }
            }
            
            Button(role: .destructive, action: vm.requestDelete) {
                IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
            }
        }
    }
}
