//
//  ComposerHint.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct ComposerHint {
    static let maxLength = 500
    
    let text: String?
    let canSend: Bool
    let isFull: Bool
    let showsUltra: Bool
    let showsPremium: Bool
    let showsUpdate: Bool
    
    init(
        draft: String,
        availability: AIAvailability,
        isOnline: Bool,
        isAnswering: Bool,
        isAnsweringElsewhere: Bool,
        messageCount: Int,
        canPurchase: Bool,
        status: AIStatusText,
        now: Date
    ) {
        let trimmed = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if messageCount > AssistantStore.messageLimit - AssistantStore.turnRoom {
            self.init(text: L10n("Assistant.full"), isFull: true)
        } else if availability == .hidden {
            self.init(text: L10n("AI.unavailable"))
        } else if availability == .paywall {
            self.init(text: L10n("Trends.closed"), showsPremium: true)
        } else if availability == .updateRequired {
            self.init(text: L10n("AI.update.message"), showsUpdate: true)
        } else if isAnswering {
            self.init(text: nil)
        } else if isAnsweringElsewhere {
            self.init(text: L10n("Assistant.otherChat"))
        } else if case .resting(let date) = availability {
            self.init(text: String(format: L10n("Assistant.resting"), status.resetText(date, now: now)))
        } else if case .exhausted(_, let plan) = availability {
            self.init(text: status.footer(availability, now: now), showsUltra: plan == "premium" && canPurchase)
        } else if availability == .unavailable {
            self.init(text: L10n("AI.unavailable"))
        } else if !isOnline {
            self.init(text: L10n("Paywall.error.network"))
        } else if trimmed.utf16.count > Self.maxLength {
            self.init(text: L10n("Chat.tooLong"))
        } else {
            self.init(text: status.footer(availability, now: now), canSend: !trimmed.isEmpty)
        }
    }
    
    private init(text: String?, canSend: Bool = false, isFull: Bool = false, showsUltra: Bool = false, showsPremium: Bool = false, showsUpdate: Bool = false) {
        self.text = text
        self.canSend = canSend
        self.isFull = isFull
        self.showsUltra = showsUltra
        self.showsPremium = showsPremium
        self.showsUpdate = showsUpdate
    }
}
