//
//  CategoryRecencyTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct CategoryRecencyTests {
    private let groceries = PaymentCategory(preset: .groceries, kind: .spending, sortOrder: 0)
    private let cafes = PaymentCategory(preset: .dining, kind: .spending, sortOrder: 1)
    private let transport = PaymentCategory(preset: .transport, kind: .spending, sortOrder: 2)
    private let health = PaymentCategory(preset: .health, kind: .spending, sortOrder: 3)
    private let home = PaymentCategory(preset: .household, kind: .spending, sortOrder: 4)
    private let gifts = PaymentCategory(preset: .gifts, kind: .spending, sortOrder: 5)
    
    private var all: [PaymentCategory] {
        [groceries, cafes, transport, health, home, gifts]
    }
    
    private func day(_ value: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(value) * 86_400)
    }
    
    @Test func recentlyUsedComeFirstAndTheRestKeepTheirOrder() {
        let recency = CategoryRecency(uses: [
            (groceries.id, day(1)),
            (health.id, day(5)),
            (transport.id, day(3)),
            (nil, day(9))
        ])
        
        #expect(recency.ordered(all).map(\.id) == [health, transport, groceries, cafes, home, gifts].map(\.id))
    }
    
    @Test func theLatestUseOfACategoryCounts() {
        let recency = CategoryRecency(uses: [
            (groceries.id, day(8)),
            (cafes.id, day(5)),
            (groceries.id, day(1))
        ])
        
        #expect(recency.ordered(all).prefix(2).map(\.id) == [groceries, cafes].map(\.id))
    }
    
    @Test func sameDayKeepsTheUserOrder() {
        let recency = CategoryRecency(uses: [(transport.id, day(2)), (cafes.id, day(2))])
        
        #expect(recency.ordered(all).prefix(3).map(\.id) == [cafes, transport, groceries].map(\.id))
    }
    
    @Test func onlyFourRecentMoveForward() {
        let recency = CategoryRecency(uses: [
            (gifts.id, day(6)),
            (home.id, day(5)),
            (health.id, day(4)),
            (transport.id, day(3)),
            (cafes.id, day(2))
        ])
        
        #expect(recency.ordered(all).map(\.id) == [gifts, home, health, transport, groceries, cafes].map(\.id))
    }
    
    @Test func shortListsKeepTheUserOrder() {
        let recency = CategoryRecency(uses: [(health.id, day(5))])
        let short = [groceries, cafes, transport, health]
        
        #expect(recency.ordered(short).map(\.id) == short.map(\.id))
    }
    
    @Test func noUsesKeepTheListAsIs() {
        #expect(CategoryRecency(uses: []).ordered(all).map(\.id) == all.map(\.id))
    }
    
    @Test func unknownCategoriesAreIgnored() {
        let recency = CategoryRecency(uses: [(UUID(), day(9)), (cafes.id, day(1))])
        
        #expect(recency.ordered(all).map(\.id) == [cafes, groceries, transport, health, home, gifts].map(\.id))
    }
}
