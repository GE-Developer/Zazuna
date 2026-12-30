//
//  AssetsScreenTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Testing

@MainActor
struct AssetsScreenTests {
    @Test func theSumOfAssetsLeavesDebtsOut() throws {
        let usage = try Usage.premium()
        let screen = usage.run { AssetsViewModel() }
        _ = try usage.debt("Ипотека", 100_000)
        
        #expect(screen.header == nil)
        
        _ = try usage.asset("Квартира", 9_000_000)
        
        #expect(screen.header?.amount == Formatters.current.money.roundedStrings(9_000_000, code: "RUB"))
        #expect(screen.debts.openSides.count == 1)
    }
    
    @Test func anotherSegmentStartsWithoutAFocus() throws {
        let usage = try Usage.premium()
        let loan = try usage.debt("Ипотека", 100_000, minutesAgo: 2)
        _ = try usage.debt("Карта", 20_000, minutesAgo: 1)
        let screen = usage.run { AssetsViewModel() }
        screen.debts.sides[0].focus.id = loan.id.uuidString
        
        screen.segmentChanged()
        
        #expect(screen.debts.sides[0].focus.id == nil)
    }
}
