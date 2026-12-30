//
//  OwnerItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct OwnerItemFactoryTests {
    private let factory = OwnerItemFactory()
    private let joined = Fixture.moment("2026-12-12", 12)
    private let paidUntil = Fixture.moment("2027-12-23", 12)
    private let balanceDay = Fixture.moment("2026-12-23", 12)
    
    // MARK: - People
    
    @Test func peopleAreRankedByCostAndEqualsKeepTheServerOrder() {
        let people = [
            person("Payer", plan: .premium),
            person("Second", tokens: 10_000, cost: 1),
            person("First", tokens: 402_000, cost: 2),
            person("Third", tokens: 9_000, cost: 1)
        ]
        let items = report(people).people
        
        #expect(items.map { $0.title } == ["First", "Second", "Third", "Payer"])
        #expect(items.map { $0.place } == ["1", "2", "3", "4"])
        #expect(items.map { $0.isSubscribed } == [false, false, false, true])
    }
    
    @Test(arguments: [
        (OwnerPlan.ultra, true, "Ultra until Dec 23, 2027"),
        (.premium, true, "Premium until Dec 23, 2027"),
        (.premium, false, "Premium Lifetime"),
        (.gift, false, "Gift"),
        (nil, false, "Joined Dec 12, 2026")
    ] as [(OwnerPlan?, Bool, String)])
    func theSecondLineTellsThePlan(plan: OwnerPlan?, hasEnd: Bool, text: String) {
        let items = report([person("Anna", plan: plan, until: hasEnd ? paidUntil : nil), person(plan: plan, until: hasEnd ? paidUntil : nil)]).people
        
        #expect(items.map { $0.title } == ["Anna", "anna@\u{200B}example.\u{200B}com"])
        #expect(items.map { $0.subtitle } == ["anna@\u{200B}example.\u{200B}com\n" + text, text])
    }
    
    @Test func theUseIsShownOnlyWhenThereIsAny() {
        let items = report([
            person("Anna", tokens: 402_000, cost: 1.2),
            person("Boris", tokens: 900, cost: 0.004),
            person("Clara")
        ]).people
        
        #expect(items.map { $0.cost?.full } == ["$1.20", "<$0.01", nil])
        #expect(items.map { $0.tokens } == ["402K tokens", "900 tokens", nil])
        #expect(items.first?.accessibilityLabel == "1, Anna, anna@example.com, Joined Dec 12, 2026, $1.20, 402K tokens")
        #expect(items.last?.accessibilityLabel == "3, Clara, anna@example.com, Joined Dec 12, 2026, no AI use")
    }
    
    @Test func theTotalsAreShortAndTheFooterTellsAboutACappedList() {
        let all = report([person("Anna")])
        let capped = report([person("Anna")], count: 1_812)
        
        #expect(all.registered == "1")
        #expect(all.subscribed == "0")
        #expect(all.cost == "$0.61")
        #expect(all.tokens == "190K")
        #expect(all.footer == nil)
        #expect(capped.registered == "1,812")
        #expect(capped.footer == "The first 1 of 1,812 people")
    }
    
    // MARK: - OpenAI
    
    @Test func aRefusalForLackOfCreditsWinsOverEverything() {
        for problem in [nil, OpenAIProblem.noKey, .keyRejected, .unavailable] {
            let item = openAI(balance: 20, spent: 11.4, problem: problem, isRefused: true)
            
            #expect(item.value?.full == "Out of credits")
            #expect(item.isLow)
            #expect(item.subtitle == "OpenAI refused the last request")
            #expect(item.canEnter == (problem == nil || problem == .unavailable))
        }
    }
    
    @Test func aProblemHidesTheFigure() {
        let noKey = openAI(balance: 20, spent: 11.4, problem: .noKey)
        let rejected = openAI(balance: 20, spent: 11.4, problem: .keyRejected)
        let unavailable = openAI(balance: 20, problem: .unavailable)
        
        #expect(noKey == OpenAIMoneyItem(subtitle: "Add OPENAI_ADMIN_KEY in Supabase Secrets", canEnter: false))
        #expect(rejected.value?.full == "—")
        #expect(rejected.subtitle == "OpenAI refused the admin key")
        #expect(!rejected.canEnter)
        #expect(unavailable.value?.full == "—")
        #expect(unavailable.subtitle == "OpenAI didn't answer")
        #expect(unavailable.canEnter)
    }
    
    @Test func theFigureIsTheBalanceWithoutTheSpending() {
        let left = openAI(balance: 20, spent: 11.4)
        
        #expect(openAI() == OpenAIMoneyItem(isInvitation: true, subtitle: "Enter the balance", canEnter: true))
        #expect(left.value?.full == "≈ $8.60")
        #expect(left.value?.spokenText == "about $8.60")
        #expect(left.subtitle == "$20.00 on Dec 23, 2026, $11.40 spent since")
        #expect(!left.isLow)
        
        for spent in [20, 25] as [Decimal] {
            let empty = openAI(balance: 20, spent: spent)
            
            #expect(empty.value?.full == "≈ $0.00")
            #expect(empty.isLow)
            #expect(empty.subtitle == "Topped up? Enter the new balance")
            #expect(empty.canEnter)
        }
    }
    
    // MARK: - Messages
    
    @Test func theLimitTellsWhenToTryAgain() {
        let resetsAt = Fixture.moment("2026-12-23", 14 + 35.0 / 60)
        
        #expect(Fixture.plain(factory.message(of: AIFailure(.attempts, resetsAt: resetsAt))) == "Too many attempts. Try again after 2:35 PM.")
        #expect(factory.message(of: AIFailure(.attempts)) == "Too many attempts. Try again later.")
    }
    
    // MARK: - Helpers
    
    private func person(_ name: String? = nil, plan: OwnerPlan? = nil, until: Date? = nil, tokens: Int = 0, cost: Decimal = 0) -> OwnerPerson {
        OwnerPerson(id: UUID(), name: name, email: "anna@example.com", createdAt: joined, plan: plan, expiresAt: until, tokens: tokens, costUSD: cost)
    }
    
    private func report(_ people: [OwnerPerson], count: Int? = nil, openAI: OpenAIMoney? = nil) -> OwnerReportItem {
        factory.item(for: OwnerReport(
            people: people,
            peopleCount: count ?? people.count,
            subscribedCount: 0,
            tokens: 190_000,
            costUSD: 0.61,
            openAI: openAI ?? OpenAIMoney(balanceUSD: nil, balanceAt: nil, spentUSD: nil, problem: nil, isRefused: false)
        ))
    }
    
    private func openAI(balance: Decimal? = nil, spent: Decimal? = nil, problem: OpenAIProblem? = nil, isRefused: Bool = false) -> OpenAIMoneyItem {
        let money = OpenAIMoney(balanceUSD: balance, balanceAt: balance.map { _ in balanceDay }, spentUSD: spent, problem: problem, isRefused: isRefused)
        return report([], openAI: money).openAI
    }
}
