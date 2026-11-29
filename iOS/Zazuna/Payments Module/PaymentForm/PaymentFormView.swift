//
//  PaymentFormView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PaymentFormView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var vm: PaymentFormViewModel
    
    @FocusState private var focus: InputField?
    
    private let onFinish: () -> Void
    
    init(payment: Payment, isNew: Bool, onFinish: @escaping () -> Void) {
        _vm = State(initialValue: PaymentFormViewModel(payment: payment, isNew: isNew))
        self.onFinish = onFinish
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .paymentAlerts(vm.actions)
            .paywall($vm.paywall)
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: vm.categoryKind) { vm.payment.categoryID = $0 }
            .alert(vm.notificationsAlertTitle, isPresented: $vm.isShowingNotificationsAlert) {
                Button(vm.openSettingsTitle, action: openSystemSettings)
                Button(vm.titles.cancel, role: .cancel) {}
            } message: {
                Text(vm.notificationsAlertMessage)
            }
            .onChange(of: vm.payment.reminder) { requestNotifications() }
            .task(id: vm.payment.name) { await vm.searchIcons() }
            .onChange(of: vm.payment.categoryID) { vm.selectionChanged() }
            .onChange(of: vm.payment.icon) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
            .alert(vm.priceQuestion, isPresented: $vm.isShowingPriceQuestion) {
                Button(vm.newPriceTitle) { save(keepingOldPrice: true) }
                Button(vm.fixPriceTitle) { save(keepingOldPrice: false) }
                Button(vm.titles.cancel, role: .cancel) {}
            }
            .alert(vm.currencyQuestion, isPresented: $vm.isShowingCurrencyQuestion) {
                Button(vm.changeCurrencyTitle, role: .destructive, action: confirmCurrency)
                Button(vm.titles.cancel, role: .cancel) {}
            } message: {
                Text(vm.currencyMessage)
            }
            .navigationBarBackButtonHidden(vm.isNew && vm.hasChanges)
    }
}

// MARK: - Builder
extension PaymentFormView {
    private var content: some View {
        Form {
            PreviewSection {
                PaymentRow(item: vm.previewItem)
            }
            
            main
            AmountSection(titles: vm.titles, hint: vm.amountHint, amount: $vm.amount, currency: $vm.payment.currencyCode, focus: $focus)
            category
            schedule
            
            NoteSection(title: vm.titles.note, hint: vm.websiteHint, text: $vm.payment.purpose, focus: $focus) {
                websiteField
            }
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: vm.requestDelete)
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            isCloseShown: !vm.isNew || vm.hasChanges,
            save: vm.save,
            finish: onFinish
        )
    }
    
    private var main: some View {
        Section {
            FormPicker(title: vm.kindTitle, values: PaymentKind.allCases, selection: $vm.kind, label: \.title)
            FormTextField(title: vm.titles.name, field: .name, text: $vm.payment.name, focus: $focus)
            iconField
        } footer: {
            FormHint(text: vm.nameHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var iconField: some View {
        if vm.hasIconSuggestions {
            FormField(title: vm.iconTitle) {
                IconSuggestions(
                    suggestions: vm.iconSuggestions,
                    name: vm.payment.name,
                    colorHex: vm.payment.colorHex,
                    selection: $vm.payment.icon
                )
            }
        }
    }
    
    private var category: some View {
        CategoryChips(categories: vm.categories, titles: vm.titles, selection: $vm.payment.categoryID) {
            vm.isShowingCategories = true
        }
    }
    
    private var schedule: some View {
        Section {
            DatePicker(vm.dateTitle, selection: $vm.firstBillDate, in: vm.earliestDate..., displayedComponents: .date)
                .rowHeight(.field)
            FormPicker(title: vm.titles.cycle, values: BillingCycle.allCases, selection: $vm.cycle, label: \.title)
            endDate
            reminderPicker
        } footer: {
            FormHint(text: vm.scheduleHint)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var endDate: some View {
        Toggle(vm.hasEndDateTitle, isOn: $vm.hasEndDate.animation(.zazuna(reduceMotion: reduceMotion)))
            .rowHeight(.field)
        
        if vm.hasEndDate {
            DatePicker(selection: $vm.lastBillDate, in: vm.endDateRange, displayedComponents: .date) {
                endDateLabel
            }
            .rowHeight(.field)
        }
    }
    
    private var endDateLabel: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(vm.endDateTitle)
            
            if let summary = vm.endDateSummary {
                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .contentTransition(.numericText())
            }
        }
    }
    
    private var websiteField: some View {
        FormTextField(title: vm.websiteTitle, field: .website, text: $vm.payment.website, focus: $focus)
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }
    
    @ViewBuilder
    private var reminderPicker: some View {
        if vm.canRemind {
            FormPicker(
                title: vm.reminderTitle,
                values: ReminderOffset.allCases,
                selection: $vm.payment.reminder,
                label: \.title
            )
        } else {
            lockedReminder
        }
    }
    
    private var lockedReminder: some View {
        Button(action: { vm.paywall = .reminders }) {
            LabeledContent {
                Image.system.lock
                    .foregroundStyle(Color.zazuna.secondaryText)
            } label: {
                Text(vm.reminderTitle)
                    .foregroundStyle(Color.zazuna.mainText)
            }
            .rowHeight(.field)
        }
    }
}

// MARK: - Logic
extension PaymentFormView {
    private func requestNotifications() {
        Task { await vm.reminderChanged() }
    }
    
    private func openSystemSettings() {
        guard let url = vm.systemSettingsURL else { return }
        openURL(url)
    }
    
    private func save(keepingOldPrice: Bool) {
        guard withAnimation(.zazuna(reduceMotion: reduceMotion), { vm.save(keepingOldPrice: keepingOldPrice) }) else { return }
        onFinish()
    }
    
    private func confirmCurrency() {
        guard withAnimation(.zazuna(reduceMotion: reduceMotion), { vm.confirmCurrency() }) else { return }
        onFinish()
    }
}
