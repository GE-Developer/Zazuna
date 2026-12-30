//
//  ShareGroupTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct ShareGroupTests {
    private let group = ShareGroup(shares: ShareCalculator().shares([Fixture.slice("food", 60), Fixture.slice("taxi", 30), Fixture.slice(CostShare.otherID, 10)], otherTitle: "Other"))
    private let items: [String?] = ["food", "taxi", nil, "pharmacy", "food"]
    
    private func grouped(_ slices: [ShareCalculator.Slice]) -> ShareGroup {
        ShareGroup(shares: ShareCalculator().shares(slices, otherTitle: "Other"))
    }
    
    @Test func focusNeedsAnIDAndASecondShare() {
        let single = ShareGroup(shares: ShareCalculator().shares([Fixture.slice("food", 60)], otherTitle: "Other"))
        
        #expect(group.share(id: nil) == nil)
        #expect(single.share(id: "food") == nil)
        #expect(group.share(id: "food")?.id == "food")
    }
    
    @Test func withoutAShareEveryItemStays() {
        #expect(group.filtered(items, by: nil) { $0 } == items)
    }
    
    @Test func categoryShareKeepsOnlyItsOwnItems() throws {
        let food = try #require(group.share(id: "food"))
        
        #expect(group.filtered(items, by: food) { $0 } == ["food", "food"])
    }
    
    @Test func otherShareKeepsWhatNoNamedShareClaims() throws {
        let other = try #require(group.share(id: CostShare.otherID))
        let shown = group.filtered(items, by: other) { $0 }
        
        #expect(shown == [nil, "pharmacy"])
        #expect(shown == items.filter { group.contains($0, in: other) })
    }
    
    @Test func otherShareHoldsUncategorizedFoldedAndUnlistedCategories() throws {
        let named = "abcdefghijkl".enumerated().map { Fixture.slice(String($0.element), Decimal(120 - $0.offset * 10)) }
        let group = grouped(named + [Fixture.slice(CostShare.otherID, 5)])
        let other = try #require(group.shares.last)
        let a = try #require(group.shares.first)
        
        #expect(group.shares.count == ShareColor.paletteSize)
        #expect(other.isOther)
        #expect(other.amount == 15)
        #expect(group.contains(nil, in: other))
        #expect(group.contains("l", in: other))
        #expect(!group.contains("k", in: other))
        #expect(group.contains("never-seen", in: other))
        #expect(!group.contains("a", in: other))
        #expect(group.contains("a", in: a))
        #expect(!group.contains(nil, in: a))
    }
    
    @Test func focusNeedsAtLeastTwoShares() {
        let single = grouped([Fixture.slice("a", 10)])
        let pair = grouped([Fixture.slice("a", 10), Fixture.slice("b", 5)])
        
        #expect(single.share(id: "a") == nil)
        #expect(pair.share(id: "b")?.id == "b")
        #expect(pair.share(id: "gone") == nil)
    }
}
