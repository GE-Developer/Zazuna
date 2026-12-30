//
//  SessionViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class SessionViewModel {
    var widgetSource: WidgetSource? {
        widgets.source
    }
    
    var balanceKey: [AnyHashable]? {
        balanceSettings.isOn ? balanceService.key + [Calendar.zazuna.dayString(from: today)] : nil
    }
    
    var languageID: String {
        language.currentLanguageID
    }
    
    var payments: [Payment] {
        paymentStore.payments
    }
    
    var isPremium: Bool {
        purchases.isPremium
    }
    
    var premiumUntil: Date? {
        purchases.premiumUntil
    }
    
    var isShowingRemoteReset: Bool {
        get { sync.isDataResetElsewhere && !router.isAssistantOnScreen }
        set { if !newValue { sync.dismissResetNotice() } }
    }
    
    var isShowingUpdateNotice: Bool {
        get { sync.isShowingUpdateNotice && !router.isAssistantOnScreen }
        set { if !newValue { sync.dismissUpdateNotice() } }
    }
    
    var storeURL: URL? {
        AppLink.appStore.url
    }
    
    var remoteResetTitle: String {
        L10n("Account.DeleteData.done")
    }
    
    var remoteResetMessage: String {
        L10n("Account.DeleteData.remote")
    }
    
    var updateTitle: String {
        L10n("Sync.Update.title")
    }
    
    var updateMessage: String {
        L10n("Sync.Update.message")
    }
    
    var updateActionTitle: String {
        L10n("Sync.Update.action")
    }
    
    var laterTitle: String {
        L10n("Sync.Update.later")
    }
    
    private var today = AppDependencies.now
    
    let titles = CommonTitles()
    
    private let language = LanguageManager.shared
    private let sync = SyncManager.shared
    private let paymentStore = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let widgets = WidgetUpdater.shared
    private let reminders = ReminderManager.shared
    private let balanceSettings = BalanceSettings.shared
    private let balanceService = BalanceService.shared
    private let router = AppRouter.shared
    
    func start() {
        router.startSession()
    }
    
    func refreshDay() {
        today = AppDependencies.now
        rescheduleReminders()
        updateWidgets(widgetSource)
    }
    
    func updateWidgets(_ source: WidgetSource?) {
        guard let source else { return }
        widgets.update(source)
    }
    
    func refreshBalance() async {
        guard balanceSettings.isOn else {
            balanceService.reset()
            return
        }
        
        await balanceService.refresh(today: today)
    }
    
    func rescheduleReminders() {
        reminders.reschedule(for: isPremium ? payments : [], until: premiumUntil)
    }
}
