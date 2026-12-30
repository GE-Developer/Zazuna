//
//  HomeTitlesTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Testing

@MainActor
struct HomeTitlesTests {
    @Test func addOnTheDebtsSegmentAddsADebt() throws {
        let usage = try Usage()
        usage.router.selectedTab = .assets
        usage.router.assetsSegment = .debts
        
        let home = usage.run { HomeViewModel() }
        
        #expect(home.addTitle == AssetsSegment.debts.addTitle)
        #expect(home.addTitle != AssetsSegment.assets.addTitle)
    }
    
    @Test func addOnTrendsAddsASpend() throws {
        let usage = try Usage()
        usage.router.selectedTab = .trends
        
        let home = usage.run { HomeViewModel() }
        
        #expect(home.addTitle == JournalKind.spending.addTitle)
        #expect(home.secondTitle == JournalKind.income.addTitle)
    }
}
