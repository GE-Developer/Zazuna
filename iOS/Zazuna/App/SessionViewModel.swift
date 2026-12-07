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
    var widgetSource: WidgetSource {
        widgets.source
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
    
    var timeZoneRevision: Int {
        timeZone.revision
    }
    
    var isShowingRemoteReset: Bool {
        get { sync.isDataResetElsewhere }
        set { if !newValue { sync.dismissResetNotice() } }
    }
    
    var isShowingUpdateNotice: Bool {
        get { sync.isShowingUpdateNotice }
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
    
    var okTitle: String {
        L10n("Payments.Action.ok")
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
    
    private let language = LanguageManager.shared
    private let sync = SyncManager.shared
    private let paymentStore = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let widgets = WidgetUpdater.shared
    private let reminders = ReminderManager.shared
    private let timeZone = TimeZoneObserver.shared
    private let router = AppRouter.shared
    
    func start() {
        router.startSession()
    }
    
    func refreshDay() {
        rescheduleReminders()
        updateWidgets()
    }
    
    func updateWidgets() {
        widgets.update()
    }
    
    func rescheduleReminders() {
        reminders.reschedule(for: isPremium ? payments : [], until: premiumUntil)
    }
}
