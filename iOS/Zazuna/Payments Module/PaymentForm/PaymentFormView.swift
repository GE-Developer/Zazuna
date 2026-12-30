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
    @Environment(\.isFormSaved) private var isFormSaved
    
    @State private var vm: PaymentFormViewModel
    
    @FocusState private var focus: InputField?
    
    private let onFinish: @MainActor () -> Void
    
    init(payment: Payment, original: Payment? = nil, isNew: Bool, marks: Set<AIField> = [], onFinish: @escaping @MainActor () -> Void) {
        _vm = State(initialValue: PaymentFormViewModel(payment: payment, original: original, isNew: isNew, marks: marks))
        self.onFinish = onFinish
    }
    
    var body: some View {
        content
            .navigationTitle(vm.title)
            .navigationBarTitleDisplayMode(.inline)
            .actionAlerts(vm.actions)
            .paywall($vm.paywall)
            .categoriesSheet(isPresented: $vm.isShowingCategories, kind: vm.categoryKind) { vm.payment.categoryID = $0 }
            .alert(vm.notificationsAlertTitle, isPresented: $vm.isShowingNotificationsAlert) {
                Button(vm.openSettingsTitle) { openSystemSettings() }
                Button(vm.titles.cancel, role: .cancel) {}
            } message: {
                Text(vm.notificationsAlertMessage)
            }
            .onAppear { checkReminder() }
            .onChange(of: vm.payment.reminder) { requestNotifications() }
            .task(id: vm.payment.name) { await vm.searchIcons() }
            .onChange(of: vm.payment.categoryID) { vm.selectionChanged() }
            .closeWhenDeleted(vm.isDeleted)
            .alert(vm.priceQuestion, isPresented: $vm.isShowingPriceQuestion) {
                Button(vm.newPriceTitle) { save(keepingOldPrice: true) }
                Button(vm.fixPriceTitle) { save(keepingOldPrice: false) }
                Button(vm.titles.cancel, role: .cancel) {}
            }
            .confirmAlert(
                vm.currencyQuestion,
                isPresented: $vm.isShowingCurrencyQuestion,
                actionTitle: vm.changeCurrencyTitle,
                cancelTitle: vm.titles.cancel,
                message: vm.currencyMessage
            ) {
                confirmCurrency()
            }
    }
}

// MARK: - Builder
extension PaymentFormView {
    private var content: some View {
        Form {
            AmountHero(titles: vm.titles, hint: vm.hints.amount, amount: $vm.amount, currency: $vm.payment.currencyCode, focus: $focus)
            main
            category
            schedule
            
            NoteSection(title: vm.titles.note, hint: vm.websiteHint, text: $vm.payment.purpose, focus: $focus) {
                websiteField
            }
            
            if !vm.isNew {
                DeleteSection(title: vm.deleteTitle, action: { vm.requestDelete() })
            }
        }
        .inputForm(
            focus: $focus,
            titles: vm.titles,
            canSave: vm.canSave,
            hasChanges: vm.hasChanges,
            currency: $vm.payment.currencyCode,
            save: { vm.save() },
            finish: onFinish
        )
    }
    
    private var main: some View {
        Section {
            FormTextField(title: vm.titles.name, field: .name, text: $vm.payment.name, focus: $focus)
            iconField
        } footer: {
            FormHint(text: vm.hints.name)
        }
        .listRowBackground(Color.zazuna.groupBackground)
    }
    
    @ViewBuilder
    private var iconField: some View {
        if vm.hasIconSuggestions {
            FormField(title: vm.titles.icon) {
                IconSuggestions(
                    suggestions: vm.iconSuggestions,
                    name: vm.payment.name,
                    colorHex: vm.payment.colorHex,
                    selection: $vm.icon
                )
            }
        }
    }
    
    private var category: some View {
        CategoryChips(categories: vm.categories, titles: vm.titles, hint: vm.hints.category, selection: $vm.payment.categoryID) {
            vm.isShowingCategories = true
        }
    }
    
    private var schedule: some View {
        Section {
            DatePicker(vm.dateTitle, selection: $vm.firstBillDate, in: vm.earliestDate..., displayedComponents: .date)
                .rowHeight(.field)
            FormPicker(title: vm.titles.cycle, values: BillingCycle.allCases, selection: $vm.cycle, label: { $0.title })
            
            OptionalDateRows(
                title: vm.hasEndDateTitle,
                dateTitle: vm.endDateTitle,
                summary: vm.endDateSummary,
                range: vm.endDateRange,
                isOn: $vm.hasEndDate,
                date: $vm.lastBillDate
            )
            
            reminderPicker
        } footer: {
            FormHint(text: vm.hints.schedule)
        }
        .listRowBackground(Color.zazuna.groupBackground)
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
                label: { $0.title }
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
    
    private func checkReminder() {
        Task { await vm.reminderOnAppear() }
    }
    
    private func openSystemSettings() {
        guard let url = vm.systemSettingsURL else { return }
        openURL(url)
    }
    
    private func save(keepingOldPrice: Bool) {
        guard withAnimation(.zazuna(reduceMotion: reduceMotion), { vm.save(keepingOldPrice: keepingOldPrice) }) else { return }
        isFormSaved?.wrappedValue = true
        onFinish()
    }
    
    private func confirmCurrency() {
        guard withAnimation(.zazuna(reduceMotion: reduceMotion), { vm.confirmCurrency() }) else { return }
        isFormSaved?.wrappedValue = true
        onFinish()
    }
}
