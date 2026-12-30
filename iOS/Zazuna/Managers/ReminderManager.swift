//
//  ReminderManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation
import UserNotifications

@MainActor
final class ReminderManager: NSObject {
    private var center: UNUserNotificationCenter { .current() }
    
    static let shared = ReminderManager()
    
    nonisolated private static let paymentKey = "payment"
    
    private let planner = ReminderPlanner()
    
    func configure() {
        center.delegate = self
    }
    
    nonisolated func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }
    
    nonisolated func isAllowed() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus != .denied
    }
    
    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
    
    func reschedule(for payments: [Payment], until end: Date?) {
        center.removeAllPendingNotificationRequests()
        
        for reminder in planner.reminders(for: payments, now: AppDependencies.now, until: end) {
            center.add(request(for: reminder), withCompletionHandler: nil)
        }
    }
    
    private func request(for reminder: Reminder) -> UNNotificationRequest {
        let locale = LanguageManager.shared.locale
        let payment = reminder.payment
        let amount = payment.amount.map { MoneyFormatter(locale: locale).string($0, code: payment.currencyCode) }
        let date = DayFormatter(locale: locale).string(reminder.dueDate)
        let title = reminder.isOnDueDay ? L10n("Reminder.Title.today") : L10n("Reminder.Title.soon")
        
        let content = UNMutableNotificationContent()
        content.title = String(format: title, payment.name)
        content.body = amount.map { String(format: L10n("Reminder.body"), $0, date) } ?? date
        content.sound = .default
        content.userInfo = [Self.paymentKey: payment.id.uuidString]
        
        var components = Calendar.zazuna.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reminder.fireDate
        )
        components.calendar = .zazuna
        
        return UNNotificationRequest(
            identifier: reminder.id,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
    }
}

extension ReminderManager: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
    
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let value = response.notification.request.content.userInfo[Self.paymentKey] as? String
        guard let id = value.flatMap({ UUID(uuidString: $0) }) else { return }
        
        await AppRouter.shared.open(.payment(id))
    }
}
