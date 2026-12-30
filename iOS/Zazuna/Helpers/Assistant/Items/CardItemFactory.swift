//
//  CardItemFactory.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct CardItemFactory {
    static var key: [AnyHashable] {
        [
            SpendStore.shared.revision,
            SpendStore.incomes.revision,
            PaymentStore.shared.revision,
            IncomePlanStore.shared.revision,
            GoalStore.shared.revision,
            GoalMoveStore.shared.revision,
            DebtStore.shared.revision,
            AssetStore.shared.revision,
            AssetEntryStore.shared.revision,
            CategoryStore.shared.revision,
            BalanceStore.shared.revision,
            BalanceService.shared.current?.summary?.amount,
            ImportHistoryStore.shared.records.count,
            CurrencyManager.shared.baseCode,
            CurrencyManager.shared.entryChoice,
            CurrencyManager.shared.ratesRevision,
            BalanceSettings.shared.isOn,
            PurchaseManager.shared.isPremium,
            ProfileManager.shared.name,
            ThemeManager.shared.theme,
            AccentColorManager.shared.currentColor,
            MotionManager.shared.isBackgroundAnimated,
            HapticsManager.shared.isHapticsOn
        ]
    }
    
    private var rows: CardRowFactory {
        CardRowFactory(calendar: calendar, now: now)
    }
    
    private var ages: CardAgeFormatter {
        CardAgeFormatter(locale: locale, calendar: calendar, now: now)
    }
    
    private var values: CardValueFormatter {
        CardValueFormatter(locale: locale, calendar: calendar)
    }
    
    private let writer: CardWriter
    private let locale: Locale
    private let calendar: Calendar
    private let now: Date
    private let ops: @MainActor () -> CardOpFactory
    
    init(writer: CardWriter, locale: Locale, calendar: Calendar, now: Date, ops: @escaping @MainActor () -> CardOpFactory) {
        self.writer = writer
        self.locale = locale
        self.calendar = calendar
        self.now = now
        self.ops = ops
    }
    
    func item(for message: AssistantMessage) -> CardItem? {
        switch message.payload {
        case .search(let card):
            .answer(AnswerCardFactory(locale: locale, calendar: calendar, now: now, rows: rows, ops: ops(), ages: ages).item(for: card, id: message.id))
        case .review(let card):
            .review(ReviewCardFactory(locale: locale, calendar: calendar, now: now, ages: ages).item(for: card, id: message.id))
        case .show(let card):
            .show(ShowCardFactory(locale: locale, calendar: calendar, now: now, rows: rows, ops: ops(), ages: ages, values: values).item(for: card, id: message.id))
        case .drafts(let card):
            .drafts(DraftsCardFactory(writer: writer, now: now, rows: rows, values: values).item(for: card, id: message.id))
        case .change(let card):
            .change(ChangeCardFactory(writer: writer, rows: rows, lines: ChangeLineFactory(values: values)).item(for: card, id: message.id))
        case .action(let card):
            .action(ActionCardFactory(action: card.action, writer: writer, rows: rows, values: values, lines: ChangeLineFactory(values: values), ops: ops).item(for: card, id: message.id))
        case .deletion(let card):
            .deletion(DeletionCardFactory(writer: writer, rows: rows, values: values, ops: ops).item(for: card, id: message.id))
        case .link(let card):
            .link(LinkCardFactory(rows: rows).item(for: card, id: message.id))
        case .question, .reply, .answer, .notice:
            nil
        }
    }
}
