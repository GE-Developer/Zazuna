//
//  PaymentDetailView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentDetailView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: PaymentDetailViewModel
    
    init(payment: Payment) {
        _vm = State(initialValue: PaymentDetailViewModel(payment: payment))
    }
    
    var body: some View {
        content
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .paymentAlerts(vm.actions)
            .paymentEditor(vm.actions)
            .onDayChange(perform: vm.refreshToday)
            .closeWhenDeleted(vm.isDeleted)
            .task(id: scenePhase) { await vm.checkNotifications() }
    }
}

// MARK: - Builder
extension PaymentDetailView {
    private var content: some View {
        List {
            header
            summary
            details
            history(vm.history)
        }
        .listScreenStyle(glow: Color.zazuna.glow(vm.payment.colorHex))
    }
    
    private var header: some View {
        DetailHeader(title: vm.payment.name, status: vm.statusText, statusColor: statusColor) {
            PaymentIconView(
                name: vm.payment.name,
                colorHex: vm.payment.colorHex,
                icon: vm.payment.icon,
                size: 72
            )
        }
    }
    
    private var summary: some View {
        DetailSummary(
            money: vm.amount,
            subtitle: vm.cycleText,
            trailing: vm.nextDateText,
            trailingSubtitle: vm.nextPaymentTitle
        ) {
            if let pausedHint = vm.pausedHint {
                PauseNotice(title: vm.activityTitle, hint: pausedHint, action: toggleActivity)
            }
            
            if vm.canMarkPaid {
                paidButton
            }
        }
    }
    
    private var paidButton: some View {
        Button(action: vm.markLatestPaid) {
            SettingsRow(title: vm.paidTitle, image: Image.system.paid, value: vm.paidValue, money: vm.paidMoney)
        }
    }
    
    private var details: some View {
        Section {
            if !vm.payment.purpose.isEmpty {
                SettingsRow(title: vm.purposeTitle, image: Image.system.purpose, value: vm.payment.purpose)
            }
            
            SettingsRow(title: vm.kindTitle, image: Image.system.kind, value: vm.kindText)
            
            if let categoryText = vm.categoryText {
                SettingsRow(title: vm.titles.category, image: Image.system.category, value: categoryText)
            }
            
            SettingsRow(title: vm.firstDateTitle, image: Image.system.calendar, value: vm.firstDateText)
            ending
            SettingsRow(title: vm.titles.currency, image: Image.system.currency, value: vm.payment.currencyCode)
            reminder
            website
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var reminder: some View {
        if vm.isReminderMuted, let url = vm.settingsURL {
            Link(destination: url) {
                SettingsRow(title: vm.reminderTitle, image: Image.system.reminder, value: vm.reminderText)
            }
            .accessibilityHint(vm.settingsHint)
        } else {
            SettingsRow(title: vm.reminderTitle, image: Image.system.reminder, value: vm.reminderText)
        }
    }
    
    @ViewBuilder
    private var ending: some View {
        if let lastDateText = vm.lastDateText {
            SettingsRow(title: vm.lastDateTitle, image: Image.system.endDate, value: lastDateText)
        }
        
        if let remaining = vm.remaining {
            SettingsRow(title: vm.remainingTitle, image: Image.system.remaining, money: remaining)
        }
    }
    
    private var website: some View {
        ExternalRow(
            title: vm.websiteTitle,
            image: Image.system.link,
            value: vm.payment.website,
            valueTruncation: .middle,
            url: vm.websiteURL
        )
    }
    
    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        DetailToolbar(editTitle: vm.titles.edit, menuTitle: vm.titles.menu, edit: vm.edit) {
            Button(action: toggleActivity) {
                IconLabel(
                    title: vm.activityTitle,
                    image: Image.system.activity(isActive: !vm.payment.isArchived)
                )
            }
            
            Button(role: .destructive, action: vm.requestDelete) {
                IconLabel(title: vm.actions.deletion.title, image: Image.system.trash)
            }
        }
    }
    
    private func history(_ history: PaymentHistory) -> some View {
        Section {
            historyButton(total: history.totalSpent)
            
            if vm.isHistoryExpanded {
                ForEach(history.entries) { entry in
                    HistoryRow(
                        date: vm.dateText(for: entry),
                        number: vm.numberText(for: entry),
                        amount: vm.money(entry.amount),
                        dotColor: dotColor(of: entry),
                        isEditable: vm.canSetPaid(entry),
                        isFirst: entry == history.entries.first,
                        isLast: entry == history.entries.last
                    )
                    .contentShape(.rect)
                    .onTapGesture { vm.markPaid(entry) }
                    .accessibilityAddTraits(vm.canSetPaid(entry) ? .isButton : [])
                    .accessibilityAction { vm.markPaid(entry) }
                }
            }
        } footer: {
            CostFooter(note: vm.unpricedText)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    private func historyButton(total: Decimal?) -> some View {
        Button(action: toggleHistory) {
            HStack(spacing: 8) {
                SettingsRow(title: vm.totalTitle, image: Image.system.card, money: total.map(vm.money))
                Image.system.expand
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .rotationEffect(.degrees(vm.isHistoryExpanded ? 180 : 0))
            }
        }
    }
}

// MARK: - Logic
extension PaymentDetailView {
    private var statusColor: Color {
        vm.payment.isArchived ? Color.zazuna.warning : Color.zazuna.info
    }
    
    private func dotColor(of entry: HistoryEntry) -> Color {
        entry.isUpcoming ? Color.zazuna.info : Color.zazuna.accent
    }
    
    private func toggleHistory() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) { vm.isHistoryExpanded.toggle() }
    }
    
    private func toggleActivity() {
        withAnimation(.zazuna(reduceMotion: reduceMotion)) { vm.toggleActivity() }
    }
}
