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
            .actionAlerts(vm.actions)
            .incomePlanDetails(vm.planActions)
            .goalDetails(vm.goalActions)
            .onDayChange { vm.refreshToday() }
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
        .compactTopMargin()
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        DetailHeader(title: vm.title, status: vm.dayText, titleLines: 6) {
            TintedIcon(image: Image.system.category(vm.category), color: vm.color, size: Metrics.headerIcon)
        }
    }
    
    private var summary: some View {
        DetailSummary(
            money: vm.amount,
            subtitle: vm.titles.amount,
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
                linkRow(action: { vm.showPlan() }) {
                    SettingsRow(title: vm.planTitle, image: Image.system.recurring, value: plan.name)
                }
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var goals: some View {
        let parts = vm.goalParts
        
        if !parts.isEmpty {
            Section {
                ForEach(parts) { part in
                    linkRow(action: { vm.goalActions.show(part.goal) }) {
                        SettingsRow(title: part.goal.name, image: Image.system.goal(part.goal.icon), money: part.amount)
                    }
                }
            } header: {
                SectionTitle(title: vm.titles.setAside)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    private func linkRow<Row: View>(action: @escaping @MainActor () -> Void, @ViewBuilder row: () -> Row) -> some View {
        Button(action: action) {
            HStack(spacing: Metrics.spaceS) {
                row()
                chevron
            }
        }
    }
    
    private var chevron: some View {
        Image.system.chevron
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.zazuna.secondaryText)
            .accessibilityHidden(true)
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        DetailToolbar(titles: vm.titles, edit: { vm.edit() }, delete: { vm.requestDelete() }) {
            if vm.canRepeat {
                IconButton(title: vm.titles.repeatToday, image: Image.system.repeatSpend, action: { vm.repeatToday() })
            }
        }
    }
}
