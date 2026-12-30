//
//  ChangeCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct ChangeCardFactoryTests {
    // MARK: - Records
    
    @Test func aChangeNamesItsFieldsAndIsReviewedInTheForm() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let card = ChangeCard(target: .payment(netflix.id), lines: [
            ChangeLine(field: .record(.amount), before: rubles(799), after: rubles(899)),
            ChangeLine(field: .record(.cycle), before: .text("monthly"), after: .text("yearly")),
            ChangeLine(field: .record(.date), before: .text(""), after: .day("2026-12-05")),
            ChangeLine(field: .record(.endDate), before: .day("2027-10-05"))
        ])
        
        usage.run {
            let item = item(for: card, in: usage)
            let titles = CommonTitles()
            
            #expect(item.target?.openedRef == .payment(netflix.id))
            #expect(item.status == nil)
            #expect(item.button?.title == L10n("Assistant.review"))
            #expect(item.button?.tap == .row(0))
            #expect(item.button?.isProminent == true)
            #expect(item.lines.map(\.title) == [titles.amount, titles.cycle, L10n("PaymentForm.firstBillDate"), L10n("PaymentForm.lastBillDate")])
            #expect(item.lines.map(\.before) == [usage.cardValues.text(rubles(799)), BillingCycle.monthly.title, nil, usage.cardValues.text(.day("2027-10-05"))])
            #expect(item.lines.map(\.after) == [usage.cardValues.text(rubles(899)), BillingCycle.yearly.title, usage.cardValues.text(.day("2026-12-05")), L10n("Assistant.none")])
        }
    }
    
    @Test func aChangeIsReadWithItsOldValueOnlyWhenItHadOne() {
        let changed = ChangeLineItem(id: 0, title: "Amount", before: "20", after: "25")
        let added = ChangeLineItem(id: 1, title: "Note", before: nil, after: "Family")
        
        #expect(changed.spokenText == "Amount 20 → 25")
        #expect(changed.text == "Amount 25")
        #expect(added.spokenText == "Note Family")
    }
    
    @Test func onlyDraftsNeedALabelAroundTheirRows() {
        let link = CardItem.link(LinkItem(id: UUID(), title: "Netflix", link: nil))
        let empty = CardItem.show(ShowCardItem(id: UUID(), summary: "No Debts", emptyText: "No Debts"))
        let drafts = CardItem.drafts(DraftsCardItem(id: UUID(), summary: "Taxi", rows: [], goals: [], goalTitle: "", newGoalTitle: "", moreTitle: "", button: nil))
        
        #expect([link, empty, drafts].map(\.hasHeading) == [true, true, false])
    }
    
    @Test func aSavedChangeIsDoneAndADeletedRecordIsGone() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 899, first: "2026-10-05")
        let lines = [ChangeLine(field: .record(.amount), before: rubles(799), after: rubles(899))]
        let card = ChangeCard(target: .payment(netflix.id), lines: lines)
        
        let saved = item(for: card.markedDone, in: usage)
        try usage.payments.delete(netflix)
        let gone = item(for: card, in: usage)
        
        #expect(saved.status == CardStatusItem(text: L10n("Assistant.saved"), isDone: true))
        #expect(saved.target?.openedRef == .payment(netflix.id))
        #expect(saved.button == nil)
        #expect(gone.status == CardStatusItem(text: L10n("Assistant.gone"), isDone: false))
        #expect(gone.target == nil)
        #expect(gone.lines.isEmpty)
        #expect(gone.button == nil)
    }
    
    @Test func aDebtThatChangesSidesSaysWhoOwes() throws {
        let usage = try Usage()
        let anna = try usage.debt("Анна", 300)
        let card = ChangeCard(target: .debt(anna.id), lines: [ChangeLine(field: .record(.direction), before: .text("borrowed"), after: .text("lent"))])
        
        let lines = item(for: card, in: usage).lines
        
        #expect(lines.map(\.title) == [L10n("Ledger.kind")])
        #expect(lines.map(\.before) == [DebtKind.borrowed.title])
        #expect(lines.map(\.after) == [DebtKind.lent.title])
    }
    
    @Test func aCategoryIsNamedInTheWordsOfItsRecord() throws {
        let usage = try Usage()
        let bank = try usage.debt("Банк", 5_000)
        let flat = try usage.asset("Квартира", 100_000)
        let titles = { (target: TargetRef) in
            item(for: ChangeCard(target: target, lines: [ChangeLine(field: .record(.code), before: .text("other"), after: .text("other"))]), in: usage).lines.map(\.after)
        }
        
        #expect(titles(.debt(bank.id)) == [DebtCategory.other.title])
        #expect(titles(.asset(flat.id)) == [AssetCategory.other.title])
    }
    
    @Test func aLockedRecordKeepsItsCardWithoutItsValues() throws {
        let usage = try Usage()
        _ = try usage.goal("Отпуск", target: 60_000, minutesAgo: 1)
        let car = try usage.goal("Машина", target: 900_000)
        let card = ChangeCard(target: .goal(car.id), lines: [ChangeLine(field: .record(.amount), before: rubles(900_000), after: rubles(950_000))])
        
        let item = item(for: card, in: usage)
        
        #expect(item.target?.isLocked == true)
        #expect(item.summary == LockedKind.goals.rowTitle)
        #expect(item.lines.isEmpty)
        #expect(item.status == nil)
        #expect(item.button == nil)
    }
    
    // MARK: - Categories
    
    @Test func aNewCategoryNameIsAppliedUnlessItIsTaken() throws {
        let usage = try Usage()
        let coffee = try usage.categories.add(name: "Кофейни", kind: .spending)
        _ = try usage.categories.add(name: "Кофе", kind: .spending)
        
        usage.run {
            let free = item(for: rename(coffee, to: "Кафе"), in: usage)
            let taken = item(for: rename(coffee, to: "кофе"), in: usage)
            let same = item(for: rename(coffee, to: "Кофейни"), in: usage)
            
            #expect(free.button?.title == L10n("Assistant.apply"))
            #expect(free.lines.map(\.after) == ["Кафе"])
            #expect(taken.status == CardStatusItem(text: L10n("Categories.Editor.message"), isDone: false))
            #expect(same.status == CardStatusItem(text: L10n("Assistant.applied"), isDone: true))
            #expect([taken, same].allSatisfy { $0.button == nil })
        }
    }
    
    // MARK: - Settings
    
    @Test func aSettingShowsItsNewValueUntilItIsApplied() throws {
        let usage = try Usage()
        let card = ChangeCard(setting: .theme, value: "dark", lines: [ChangeLine(field: .setting(.theme), before: .text("light"), after: .text("dark"))])
        
        usage.run {
            let title = SettingRowFactory().title(of: .theme)
            let asked = item(for: card, in: usage)
            let applied = item(for: card.markedDone, in: usage)
            
            #expect(asked.lines == [ChangeLineItem(id: 0, title: title, before: AppTheme.light.title, after: AppTheme.dark.title)])
            #expect(asked.title == nil)
            #expect(asked.button?.title == L10n("Assistant.apply"))
            #expect(applied.title == title)
            #expect(applied.lines.isEmpty)
            #expect(applied.status?.isDone == true)
            #expect(applied.button == nil)
        }
    }
    
    @Test func aSettingWithItsPresentValueNeedsNoTap() throws {
        let usage = try Usage()
        let line = ChangeLine(field: .setting(.mainCurrency), before: .text("RUB"), after: .text("RUB"))
        let same = item(for: ChangeCard(setting: .mainCurrency, value: "RUB", lines: [line]), in: usage)
        
        #expect(same.status == CardStatusItem(text: L10n("Assistant.applied"), isDone: true))
        #expect(same.title == L10n("Settings.currency"))
        #expect(same.button == nil)
    }
    
    @Test func aBalanceTurnedOnElsewhereNeedsNoTap() throws {
        let usage = try Usage()
        let card = ChangeCard(setting: .balance, value: "on", lines: [ChangeLine(field: .setting(.balance), before: .text("off"), after: .text("on"))])
        
        let off = item(for: card, in: usage)
        usage.run { usage.balanceSettings.choose(true) }
        let on = item(for: card, in: usage)
        
        #expect(off.lines.map(\.before) == [L10n("Assistant.off")])
        #expect(off.lines.map(\.after) == [L10n("Assistant.on")])
        #expect(off.button?.tap == .row(0))
        #expect(off.button?.isProminent == true)
        #expect(on.status == CardStatusItem(text: L10n("Assistant.applied"), isDone: true))
        #expect(on.button == nil)
    }
    
    // MARK: - Helpers
    
    private func item(for card: ChangeCard, in usage: Usage) -> ChangeCardItem {
        usage.run {
            ChangeCardFactory(writer: usage.cardWriter(), rows: usage.cardRows(), lines: ChangeLineFactory(values: usage.cardValues)).item(for: card, id: UUID())
        }
    }
    
    private func rename(_ id: UUID, to name: String) -> ChangeCard {
        ChangeCard(
            target: .category(id),
            proposal: DraftPayload(id: UUID(), type: .category, title: name),
            lines: [ChangeLine(field: .record(.title), before: .text("Кофейни"), after: .text(name))]
        )
    }
    
    private func rubles(_ amount: Decimal) -> FactValue {
        .money(MoneyValue(amount: amount, code: "RUB"))
    }
}
