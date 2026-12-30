//
//  AIStatusText.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct AIStatusText {
    let locale: Locale
    let task: AITask
    
    private let lowShare = 0.2
    private let oneDay: TimeInterval = 24 * 60 * 60
    
    init(locale: Locale, task: AITask) {
        self.locale = locale
        self.task = task
    }
    
    func failure(_ failure: AIFailure, canPurchase: Bool) -> AIFailureLine {
        let failedTitle = task.failedTitle
        
        switch failure.code {
        case .noPlan:
            return AIFailureLine(title: L10n("AI.plan.title"), message: L10n("AI.plan.message"), action: .retry)
        case .limit:
            let isPremium = failure.plan == "premium"
            let format = isPremium ? L10n("AI.limit.ultra") : L10n("AI.limit.message")
            let message = String(format: format, resetText(failure.resetsAt, now: AppDependencies.now))
            return AIFailureLine(title: L10n("AI.limit.title"), message: message, action: isPremium && canPurchase ? .ultra : .none, feedback: .warning)
        case .attempts:
            let message = String(format: L10n("AI.attempts.message"), resetText(failure.resetsAt, now: AppDependencies.now))
            return AIFailureLine(title: L10n("AI.limit.title"), message: message, feedback: .warning)
        case .budget:
            guard let pages = failure.affordablePages else {
                return AIFailureLine(title: L10n("AI.resting.title"), message: String(format: L10n("AI.resting.message"), day(failure.moneyResetsAt)), feedback: .warning)
            }
            let message = String(format: L10n("Import.budget.message"), pages, day(failure.moneyResetsAt))
            return AIFailureLine(title: L10n("Import.budget.title"), message: message, feedback: .warning)
        case .offline:
            return AIFailureLine(title: failedTitle, message: L10n("Paywall.error.network"), action: .retry)
        case .unreadable:
            return AIFailureLine(title: failedTitle, message: task.unreadableMessage, isRetryable: false)
        case .rate:
            return AIFailureLine(title: failedTitle, message: L10n("AI.rate.message"), feedback: .warning)
        case .updateRequired:
            return AIFailureLine(title: L10n("Sync.Update.title"), message: L10n("AI.update.message"), action: .update, isRetryable: false)
        case .consentRequired:
            return AIFailureLine(title: L10n("AI.unavailable.title"), message: L10n("AI.consent.needed"), feedback: .warning)
        case .aiOff, .aiUnavailable, .unauthorized, .denied:
            return AIFailureLine(title: L10n("AI.unavailable.title"), message: L10n("AI.unavailable.message"))
        case .tooLarge, .pageCeiling:
            let alert = task.tooLargeAlert
            return AIFailureLine(title: alert.title, message: alert.message, action: alert.action, feedback: alert.feedback, isRetryable: false)
        case .noParent, .parentLimit:
            return AIFailureLine(title: failedTitle, message: L10n("Chat.noExplanation"), isRetryable: false)
        case .alreadyDone, .expired, .conflict, .inProgress, .timedOut, .busy, .unavailable, .aiBusy, .aiTimeout, .aiFailed, .server:
            return AIFailureLine(title: failedTitle, message: L10n("AI.failed.message"), action: .retry)
        case .badRequest:
            return AIFailureLine(title: failedTitle, message: L10n("Auth.Error.unknown"), isRetryable: false)
        case .cancelled, .unknown:
            return AIFailureLine(title: failedTitle, message: L10n("Auth.Error.unknown"))
        }
    }
    
    func footer(_ availability: AIAvailability, now: Date) -> String? {
        switch availability {
        case .ready(let usage?) where Double(usage.left) <= Double(usage.limit) * lowShare:
            String(format: L10n("AI.left"), usage.left, usage.limit)
        case .exhausted(let usage, _):
            String(format: L10n("AI.more"), resetText(usage.resetsAt, now: now))
        case .resting(let date):
            String(format: L10n("AI.resting"), day(date))
        case .unavailable:
            L10n("AI.unavailable")
        case .updateRequired:
            L10n("AI.update.message")
        case .hidden, .paywall, .needsConsent, .ready:
            nil
        }
    }
    
    func resetText(_ date: Date?, now: Date) -> String {
        guard let date, date.timeIntervalSince(now) > oneDay else { return time(date) }
        return day(date)
    }
    
    private func time(_ date: Date?) -> String {
        guard let date else { return "" }
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened).locale(locale))
    }
    
    private func day(_ date: Date?) -> String {
        date.map { DayFormatter(locale: locale).string($0) } ?? ""
    }
}
