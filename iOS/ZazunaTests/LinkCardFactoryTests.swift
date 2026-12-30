//
//  LinkCardFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct LinkCardFactoryTests {
    @Test func aLinkToADeletedRecordLeadsNowhere() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 799, first: "2026-10-05")
        let link = LinkCard(target: .payment(netflix.id))
        let screen = LinkCard(screen: .export)
        
        let open = item(for: link, in: usage)
        try usage.payments.delete(netflix)
        let gone = item(for: link, in: usage)
        
        #expect(open.link == link)
        #expect(open.title == "Netflix")
        #expect(gone.link == nil)
        #expect(gone.title == L10n("Assistant.gone"))
        #expect(item(for: screen, in: usage).link == screen)
    }
    
    @Test func aLinkToALockedRecordKeepsItsWay() throws {
        let usage = try Usage()
        _ = try usage.asset("Квартира", 100_000, minutesAgo: 1)
        let car = try usage.asset("Машина", 20_000)
        let link = LinkCard(target: .asset(car.id))
        
        let locked = item(for: link, in: usage)
        
        #expect(locked.link == link)
        #expect(locked.title == LockedKind.assets.rowTitle)
    }
    
    @Test func aLinkToDebtsNamesTheSegmentOrTheLentSide() throws {
        let usage = try Usage()
        let titles = [AssistantScreen.debts, .lent].map { item(for: LinkCard(screen: $0), in: usage).title }
        
        #expect(titles == [AssetsSegment.debts.title, DebtKind.lent.title])
    }
    
    private func item(for card: LinkCard, in usage: Usage) -> LinkItem {
        usage.run { LinkCardFactory(rows: usage.cardRows()).item(for: card, id: UUID()) }
    }
}
