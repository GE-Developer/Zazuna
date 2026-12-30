//
//  AssistantStartersTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AssistantStartersTests {
    private var words: AssistantPayload {
        .answer(AssistantAnswer(text: "Text", points: [], values: [:], describes: []))
    }
    
    private let today = Fixture.moment("2026-12-15", 15)
    private let cafe = PaymentCategory(kind: .spending, sortOrder: 0)
    private let taxi = PaymentCategory(kind: .spending, sortOrder: 1)
    
    // MARK: - Starters
    
    @Test func anEmptyAccountGetsExamples() {
        #expect(AssistantStarters.specs(snapshot: AssistantSnapshot.reading(today: today), entry: nil) == [.example(.lunch), .example(.salary)])
    }
    
    @Test func slotsComeInOrderAndStopAtFour() {
        let entry = AssistantEntry(month: Fixture.day("2026-10-01"), categoryID: nil, side: .outflow)
        let snapshot = AssistantSnapshot.reading(
            today: today,
            categories: [cafe, taxi],
            payments: [Fixture.payment(name: "Netflix", first: "2026-01-18")],
            goals: [Goal(name: "Trip", currencyCode: "RUB")],
            debts: [Debt(name: "Loan", amount: 10_000, currencyCode: "RUB")],
            assets: [Asset(name: "Flat", amount: nil, currencyCode: "RUB", category: .realEstate)],
            spends: [
                spend(100, on: "2026-11-20", category: cafe),
                spend(300, on: "2026-12-10", category: taxi),
                spend(200, on: "2026-12-12", category: cafe)
            ]
        )
        
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: entry) == [.context(entry), .review(month: "2026-11"), .categoryThisMonth(taxi.id), .assets])
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: nil) == [.review(month: "2026-11"), .categoryThisMonth(taxi.id), .assets, .due])
    }
    
    @Test func fillersTakeTheFreeSlots() {
        let netflix = Fixture.payment(name: "Netflix", first: "2026-01-18")
        let snapshot = AssistantSnapshot.reading(
            today: today,
            payments: [netflix],
            goals: [Goal(name: "Trip", currencyCode: "RUB")],
            debts: [Debt(name: "Loan", amount: 10_000, currencyCode: "RUB")]
        )
        let focus = AssistantEntry(month: nil, categoryID: cafe.id, side: .outflow)
        
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: nil) == [.review(month: "2026-11"), .due, .debts, .goals])
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: focus) == [.context(focus), .review(month: "2026-11"), .due, .debts])
        
        let later = AssistantSnapshot.reading(today: today, payments: [Fixture.payment(name: "Netflix", first: "2026-01-28")])
        #expect(AssistantStarters.specs(snapshot: later, entry: nil) == [.review(month: "2026-11")])
    }
    
    @Test func theTopCategoryIsNotRepeatedAfterTheTrendsFocus() {
        let snapshot = AssistantSnapshot.reading(today: today, categories: [cafe], spends: [spend(200, on: "2026-12-12", category: cafe)])
        let focus = AssistantEntry(month: nil, categoryID: cafe.id, side: .outflow)
        
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: focus) == [.context(focus)])
        #expect(AssistantStarters.specs(snapshot: snapshot, entry: nil) == [.categoryThisMonth(cafe.id)])
    }
    
    // MARK: - Follow-ups
    
    @Test func searchesOfferRegroupingAndThePreviousPeriod() {
        let total = search(SearchQuery(intent: .total, kinds: [.spending]))
        let byCategory = search(SearchQuery(intent: .total, kinds: [.spending], group: .category))
        let explained = search(SearchQuery(intent: .explain))
        let compared = search(SearchQuery(intent: .compare))
        
        #expect(AssistantFollowUps.specs(for: total, next: nil) == [.group(.category), .group(.month), .group(.place)])
        #expect(AssistantFollowUps.specs(for: byCategory, next: nil) == [.group(.month), .group(.place), .previous])
        #expect(AssistantFollowUps.specs(for: explained, next: nil) == [.group(.place), .group(.month), .previous])
        #expect(AssistantFollowUps.specs(for: compared, next: nil) == [.why, .group(.category)])
        #expect(AssistantFollowUps.specs(for: compared, next: words) == [.group(.category)])
    }
    
    @Test func nothingFoundOffersWiderPeriods() {
        let empty = AssistantPayload.search(SearchCard(query: SearchQuery(words: ["pizza"]), day: "2026-12-15", baseCode: "RUB"))
        let allTime = AssistantPayload.search(SearchCard(query: SearchQuery(words: ["pizza"], preset: .allTime), day: "2026-12-15", baseCode: "RUB"))
        
        #expect(AssistantFollowUps.specs(for: empty, next: nil) == [.preset(.lastThreeMonths), .preset(.allTime)])
        #expect(AssistantFollowUps.specs(for: allTime, next: nil) == [.preset(.lastThreeMonths)])
    }
    
    @Test func reviewsAndShowCardsOfferTheirOwnChips() {
        let month = ReviewMonth(start: "2026-01", outgoing: 400, amounts: [ReviewAmount(kind: .expense, categoryID: cafe.id, amount: 400)])
        let review = AssistantPayload.review(ReviewCard(month: "2026-01", day: "2026-02-03", baseCode: "RUB", months: [month]))
        let payments = AssistantPayload.show(ShowCard(type: .payments, day: "2026-12-15"))
        let plans = AssistantPayload.show(ShowCard(type: .plans, day: "2026-12-15"))
        
        #expect(AssistantFollowUps.specs(for: review, next: nil) == [.review(month: "2025-12")])
        #expect(AssistantFollowUps.specs(for: payments, next: nil) == [.explain])
        #expect([ShowType.worth, .signals].allSatisfy { AssistantFollowUps.specs(for: .show(ShowCard(type: $0, day: "2026-12-15")), next: nil) == [.explain] })
        #expect(AssistantFollowUps.specs(for: payments, next: words).isEmpty)
        #expect(AssistantFollowUps.specs(for: plans, next: nil).isEmpty)
        #expect([FollowUpSpec.why, .explain, .review(month: "2026-11")].allSatisfy { $0.posts })
        #expect([FollowUpSpec.group(.day), .previous, .preset(.allTime)].allSatisfy { !$0.posts })
    }
    
    @Test func writeCardsAndRepliesOfferNothing() {
        let payloads: [AssistantPayload] = [
            .drafts(DraftsCard(drafts: [])),
            .action(ActionCard(action: .pause)),
            .deletion(DeletionCard(type: .spend, rows: [])),
            .change(ChangeCard(setting: .theme, value: "dark")),
            .link(LinkCard(screen: .account)),
            .reply(AssistantReplyLine(code: .unclear)),
            words
        ]
        
        #expect(payloads.allSatisfy { AssistantFollowUps.specs(for: $0, next: nil).isEmpty })
    }
    
    // MARK: - Helpers
    
    private func spend(_ amount: Decimal, on day: String, category: PaymentCategory) -> Spend {
        Spend(amount: amount, currencyCode: Usage.baseCode, day: Fixture.day(day), categoryID: category.id, createdAt: Fixture.moment(day, 9))
    }
    
    private func search(_ query: SearchQuery) -> AssistantPayload {
        .search(SearchCard(query: query, day: "2026-12-15", baseCode: "RUB", total: 100, count: 3))
    }
}
