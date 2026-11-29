//
//  ReminderPlanner.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct ReminderPlanner {
    var calendar = Calendar.zazuna
    
    private let limit = 60
    private let hour = 9
    
    func reminders(for payments: [Payment], now: Date, until end: Date? = nil) -> [Reminder] {
        let reminders = payments
            .filter { !$0.isArchived }
            .flatMap { plan(for: $0, now: now) }
            .filter { $0.fireDate < end ?? .distantFuture }
            .sorted { $0.fireDate < $1.fireDate }
        
        return Array(reminders.prefix(limit))
    }
    
    private func plan(for payment: Payment, now: Date) -> [Reminder] {
        guard let daysBefore = payment.reminder.daysBefore else { return [] }
        
        let recurrence = RecurrenceCalculator(calendar: calendar)
        
        return recurrence
            .upcomingDueDates(for: payment, from: now, count: limit + daysBefore + 1)
            .compactMap { dueDate in
                guard
                    let day = calendar.date(byAdding: .day, value: -daysBefore, to: dueDate),
                    let fireDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day),
                    fireDate > now
                else { return nil }
                
                return Reminder(payment: payment, dueDate: dueDate, fireDate: fireDate)
            }
    }
}
