//
//  IncomePlanDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct IncomePlanDetailView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: IncomePlanDetailViewModel
    
    init(plan: IncomePlan) {
        _vm = State(initialValue: IncomePlanDetailViewModel(plan: plan))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .incomePlanAlerts(vm.actions)
            .spendAlerts(vm.spendActions)
            .spendDetails(vm.spendActions)
            .onDayChange(perform: vm.refreshToday)
            .closeWhenDeleted(vm.isDeleted)
    }
}

// MARK: - Builder
extension IncomePlanDetailView {
    private var content: some View {
        List {
            header
            summary
            details
            goalSplits(vm.goalSplits)
            history(vm.history)
        }
        .listScreenStyle(glow: Color.zazuna.glow)
    }
    
    private var header: some View {
        DetailHeader(title: vm.plan.name, status: vm.statusText, statusColor: statusColor) {
            TintedIcon(image: Image.system.category(vm.category), color: vm.color, size: 72)
        }
    }
    
    private var summary: some View {
        DetailSummary(
            money: vm.amount,
            subtitle: vm.cycleText,
            trailing: vm.nextDateText,
            trailingSubtitle: vm.nextTitle
        ) {
            if let pausedHint = vm.pausedHint {
                PauseNotice(title: vm.activityTitle, hint: pausedHint, action: toggleActivity)
            }
            
            if let pendingDateText = vm.pendingDateText {
                Button(action: vm.receivePending) {
                    SettingsRow(title: vm.receiveTitle, image: Image.system.paid, value: pendingDateText)
                }
            }
        }
    }
    
    private var details: some View {
        Section {
            SettingsRow(title: vm.titles.category, image: Image.system.category, value: vm.categoryText)
            SettingsRow(title: vm.firstDateTitle, image: Image.system.calendar, value: vm.firstDateText)
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.plan.currencyCode)
            
            if !vm.plan.note.isEmpty {
                SettingsRow(title: vm.noteTitle, image: Image.system.purpose, value: vm.plan.note)
            }
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private func goalSplits(_ splits: [GoalPartItem]) -> some View {
        if !splits.isEmpty {
            Section {
                ForEach(splits) { split in
                    SettingsRow(title: vm.goalName(of: split.goal), image: Image.system.goal(split.goal.icon), money: split.amount)
                }
            } header: {
                SectionTitle(title: vm.goalsTitle)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    @ViewBuilder
    private func history(_ entries: [IncomeHistoryEntry]) -> some View {
        if !entries.isEmpty {
            Section {
                ForEach(entries) { entry in
                    HistoryRow(
                        date: vm.dateText(of: entry),
                        number: vm.statusText(of: entry),
                        amount: vm.amount(of: entry),
                        dotColor: dotColor(of: entry),
                        amountColor: amountColor(of: entry),
                        isFirst: entry == entries.first,
                        isLast: entry == entries.last
                    )
                    .contentShape(.rect)
                    .onTapGesture { vm.open(entry) }
                    .contextMenu { historyMenu(for: entry) }
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { vm.open(entry) }
                }
            } header: {
                SectionTitle(title: vm.historyTitle, isSecondary: true)
            }
            .listRowBackground(Color.zazuna.groupBackground)
        }
    }
    
    @ViewBuilder
    private func historyMenu(for entry: IncomeHistoryEntry) -> some View {
        if vm.canRestore(entry) {
            Button(action: { vm.restore(entry) }) {
                IconLabel(title: vm.restoreTitle, image: Image.system.restore)
            }
        }
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        DetailToolbar(editTitle: vm.titles.edit, menuTitle: vm.titles.menu, edit: vm.edit) {
            Button(action: toggleActivity) {
                IconLabel(title: vm.activityTitle, image: Image.system.activity(isActive: !vm.plan.isArchived))
            }
            
            Button(role: .destructive, action: vm.requestDelete) {
                IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
            }
        }
    }
}

// MARK: - Logic
extension IncomePlanDetailView {
    private var statusColor: Color {
        vm.plan.isArchived ? Color.zazuna.warning : Color.zazuna.info
    }
    
    private func toggleActivity() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) { vm.toggleActivity() }
    }
    
    private func dotColor(of entry: IncomeHistoryEntry) -> Color {
        switch entry.status {
        case .expected: vm.isOverdue(entry) ? Color.zazuna.warning : Color.zazuna.info
        case .received, .receivedOther: Color.zazuna.income
        case .skipped, .missed: Color.zazuna.timeline
        }
    }
    
    private func amountColor(of entry: IncomeHistoryEntry) -> Color {
        switch entry.status {
        case .received, .receivedOther: Color.zazuna.income
        case .expected, .skipped, .missed: Color.zazuna.secondaryText
        }
    }
}
