//
//  RootViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class RootViewModel {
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
    
    private var wasInBackground = false
    
    let language = LanguageManager.shared
    
    private let paymentStore = PaymentStore.shared
    private let purchases = PurchaseManager.shared
    private let widgets = WidgetUpdater.shared
    private let reminders = ReminderManager.shared
    private let currency = CurrencyManager.shared
    private let icons = AppIconManager.shared
    private let timeZone = TimeZoneObserver.shared
    
    func start() async {
        await purchases.start()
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
    
    func resetIconIfNeeded() async {
        await icons.resetIfNeeded()
    }
    
    func sceneChanged(isActive: Bool, isBackground: Bool) async {
        wasInBackground = wasInBackground || isBackground
        guard isActive else { return }
        
        await purchases.refreshOwned()
        
        if wasInBackground {
            await purchases.resetApprovalIfNothingPending()
            wasInBackground = false
        }
        
        await currency.refreshIfNeeded()
    }
}
