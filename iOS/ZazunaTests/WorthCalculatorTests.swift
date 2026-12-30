//
//  WorthCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct WorthCalculatorTests {
    private let calculator = WorthCalculator()
    
    private var toRubles: WorthCalculator.Conversion {
        { Fixture.exchange($0, $1, "RUB") }
    }
    
    private func asset(_ amount: Decimal?, _ category: AssetCategory = .realEstate, code: String = "RUB") -> Asset {
        Asset(amount: amount, currencyCode: code, category: category)
    }
    
    private func debt(_ left: Decimal, _ kind: DebtKind = .borrowed, code: String = "RUB") -> (debt: Debt, left: Decimal) {
        (debt: Debt(kind: kind, amount: left, currencyCode: code), left: left)
    }
    
    private func goal(_ saved: Decimal, code: String = "RUB", completed: Bool = false) -> (goal: Goal, saved: Decimal) {
        (goal: Goal(currencyCode: code, completedAt: completed ? Fixture.day("2026-11-01") : nil), saved: saved)
    }
    
    private func worth(
        assets: [Asset] = [],
        debts: [(debt: Debt, left: Decimal)] = [],
        goals: [(goal: Goal, saved: Decimal)] = [],
        balance: Decimal? = nil
    ) -> Worth {
        calculator.worth(assets: assets, debts: debts, goals: goals, balance: balance, convert: toRubles)
    }
    
    @Test func cashAndDepositsAreNotCountedTwiceWithTheBalance() {
        let worth = worth(
            assets: [asset(900_000), asset(5_000, .cash), asset(20_000, .deposits)],
            debts: [debt(300_000)],
            balance: 8_000
        )
        
        #expect(worth.net == 608_000)
        #expect(worth.assets == CostSummary(amount: 900_000))
        #expect(worth.cash == CostSummary(amount: 25_000))
        #expect(worth.balance == 8_000)
    }
    
    @Test func withoutTheBalanceEveryAssetCounts() {
        let worth = worth(assets: [asset(900_000), asset(5_000, .cash)], debts: [debt(300_000)])
        
        #expect(worth.net == 605_000)
        #expect(worth.assets == CostSummary(amount: 905_000))
        #expect(worth.cash == nil)
        #expect(worth.balance == nil)
    }
    
    @Test func balanceWithoutCashAssetsHasNothingApart() {
        #expect(worth(assets: [asset(900_000)], balance: 8_000).cash == nil)
        #expect(worth(balance: 8_000).net == 8_000)
        #expect(worth(balance: -500).net == -500)
    }
    
    @Test func moneyLentIsNamedApartAndNeverAdded() {
        let worth = worth(debts: [debt(1_000), debt(400, .lent), debt(10, .lent, code: "USD")], balance: 5_000)
        
        #expect(worth.net == 4_000)
        #expect(worth.borrowed == CostSummary(amount: 1_000))
        #expect(worth.lent == CostSummary(amount: 1_300))
    }
    
    @Test func onlyMoneyLentAddsNothingToTheWorth() {
        let worth = worth(debts: [debt(400, .lent)])
        
        #expect(worth.net == 0)
        #expect(worth.lent == CostSummary(amount: 400))
        #expect(worth.borrowed == CostSummary())
    }
    
    @Test func moneyInGoalsIsAPartOfTheBalance() {
        let worth = worth(goals: [goal(2_000), goal(700, completed: true)], balance: 5_000)
        
        #expect(worth.net == 5_000)
        #expect(worth.saved == CostSummary(amount: 2_000))
    }
    
    @Test func whatTheTotalMissesStandsNextToIt() {
        let worth = worth(
            assets: [asset(100, code: "USD"), asset(nil), asset(7, .crypto, code: "BTC"), asset(nil, .cash), asset(3, .deposits, code: "GEL")],
            debts: [debt(50, code: "GEL"), debt(60, .lent, code: "GEL"), debt(0, code: "GEL")],
            balance: 1_000
        )
        
        #expect(worth.net == 10_000)
        #expect(worth.unvaluedCount == 1)
        #expect(worth.excludedCount == 2)
        #expect(worth.cash == CostSummary(amount: 0, excludedCount: 1))
        #expect(worth.lent == CostSummary(amount: 0, excludedCount: 1))
    }
    
    @Test func cashWithoutAValueCountsAsMissedOnlyWithoutTheBalance() {
        #expect(worth(assets: [asset(nil, .cash)]).unvaluedCount == 1)
        #expect(worth(assets: [asset(nil, .cash)], balance: 0).unvaluedCount == 0)
    }
    
    @Test func debtsAboveEverythingGiveANegativeWorth() {
        #expect(worth(assets: [asset(100_000)], debts: [debt(250_000)]).net == -150_000)
    }
}
