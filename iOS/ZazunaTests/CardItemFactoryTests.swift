//
//  CardItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct CardItemFactoryTests {
    @Test func everyCardKeepsTheIDOfItsMessageAndTextHasNoCard() throws {
        let usage = try Usage()
        let cards: [AssistantPayload] = [
            .show(ShowCard(type: .goals, day: "2026-11-28")),
            .drafts(DraftsCard(drafts: [])),
            .change(ChangeCard(setting: .theme)),
            .action(ActionCard(action: .pause, rows: [])),
            .deletion(DeletionCard(type: .spend, rows: [])),
            .link(LinkCard(screen: .export))
        ]
        let texts: [AssistantPayload] = [.question(AssistantQuestion(text: "Сколько на кафе?")), .notice]
        
        usage.run {
            let factory = factory(usage)
            
            for message in cards.map({ self.message($0) }) {
                #expect(factory.item(for: message)?.id == message.id)
            }
            for message in texts.map({ self.message($0) }) {
                #expect(factory.item(for: message) == nil)
            }
        }
    }
    
    @Test func everyChangeOfARecordOrASettingMakesTheCardsNew() throws {
        let usage = try Usage.premium()
        var keys = [key(usage)]
        
        let spend = try usage.spend(350, on: "2026-11-27")
        keys.append(key(usage))
        _ = try usage.spend(5_000, on: "2026-11-27", kind: .income)
        keys.append(key(usage))
        _ = try usage.payment("Netflix", 799, first: "2026-10-05")
        keys.append(key(usage))
        try usage.plans.save(Fixture.plan())
        keys.append(key(usage))
        let goal = try usage.goal("Отпуск")
        keys.append(key(usage))
        try usage.moves.save(GoalMove(goalID: goal.id, amount: 1_000, currencyCode: "RUB", day: Usage.today))
        keys.append(key(usage))
        let debt = try usage.debt("Кредит", 10_000)
        keys.append(key(usage))
        try usage.debts.save(DebtPayment(debtID: debt.id, amount: 500, currencyCode: "RUB", day: Usage.today))
        keys.append(key(usage))
        let asset = try usage.asset("Квартира", 5_000_000)
        keys.append(key(usage))
        try usage.entries.save(Fixture.entry(.income, 30_000, assetID: asset.id))
        keys.append(key(usage))
        try usage.categories.add(name: "Кофейни", kind: .spending)
        keys.append(key(usage))
        try usage.balance.save(BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Usage.now, calendar: Fixture.calendar))
        keys.append(key(usage))
        usage.balanceSettings.choose(true)
        keys.append(key(usage))
        usage.profile.rename("Анна")
        keys.append(key(usage))
        usage.purchases.testTier = .free
        keys.append(key(usage))
        usage.currency.choose(entry: "EUR")
        keys.append(key(usage))
        usage.currency.choose(base: "USD")
        keys.append(key(usage))
        try usage.spends.delete(spend)
        keys.append(key(usage))
        
        #expect(zip(keys, keys.dropFirst()).allSatisfy { $0 != $1 })
        #expect(key(usage) == keys.last)
    }
    
    // MARK: - Helpers
    
    private func factory(_ usage: Usage) -> CardItemFactory {
        CardItemFactory(writer: usage.cardWriter(), locale: usage.cardValues.locale, calendar: Fixture.calendar, now: Usage.now) {
            CardOpFactory(calendar: Fixture.calendar, now: Usage.now)
        }
    }
    
    private func message(_ payload: AssistantPayload) -> AssistantMessage {
        AssistantMessage(id: UUID(), chatID: UUID(), order: 0, createdAt: Usage.now, payload: payload)
    }
    
    private func key(_ usage: Usage) -> [AnyHashable] {
        usage.run { CardItemFactory.key }
    }
}
