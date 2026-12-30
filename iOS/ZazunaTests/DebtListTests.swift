//
//  DebtListTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DebtListTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func eachSideHasItsOwnDebtsAndItsOwnSum() throws {
        let usage = try Usage.premium()
        _ = try usage.debt("Саша", 5_000, kind: .lent, repaid: 1_000, minutesAgo: 4)
        _ = try usage.debt("Ипотека", 100_000, repaid: 30_000, minutesAgo: 3)
        _ = try usage.debt("Карта", 20_000, minutesAgo: 2)
        let sides = usage.run { DebtListViewModel() }.openSides
        
        #expect(sides.map(\.kind) == [.borrowed, .lent])
        #expect(sides.map { $0.items.map(\.debt.name) } == [["Ипотека", "Карта"], ["Саша"]])
        #expect(sides.map(\.header.title) == [DebtKind.borrowed.title, DebtKind.lent.title])
        #expect(sides.map(\.header.amount) == [90_000, 4_000].map { money.roundedStrings($0, code: "RUB") })
    }
    
    @Test func aSideWithoutOpenDebtsIsNotShown() throws {
        let usage = try Usage.premium()
        let list = usage.run { DebtListViewModel() }
        
        #expect(!list.hasDebts)
        #expect(list.openSides.isEmpty)
        #expect(list.emptyTitle == L10n("Debts.Empty.title"))
        
        _ = try usage.debt("Залог", 500, repaid: 500, minutesAgo: 2)
        
        #expect(list.hasDebts)
        #expect(list.openSides.isEmpty)
        #expect(list.repaidItems.map(\.debt.name) == ["Залог"])
        
        _ = try usage.debt("Саша", 5_000, kind: .lent, minutesAgo: 1)
        
        #expect(list.openSides.map(\.kind) == [.lent])
    }
    
    @Test func lockedDebtsOfBothSidesStandTogether() throws {
        let usage = try Usage()
        _ = try usage.debt("Ипотека", 100_000, minutesAgo: 3)
        _ = try usage.debt("Саша", 5_000, kind: .lent, repaid: 1_000, minutesAgo: 2)
        _ = try usage.debt("Карта", 20_000, minutesAgo: 1)
        let list = usage.run { DebtListViewModel() }
        
        #expect(list.openSides.map { $0.items.map(\.debt.name) } == [["Ипотека"]])
        #expect(list.lockedItems.map(\.debt.name) == ["Саша", "Карта"])
        #expect(list.lockedItems.map(\.leftAmount) == [5_000, 20_000])
        
        usage.purchases.testTier = .premium
        
        #expect(list.openSides.map(\.kind) == [.borrowed, .lent])
        #expect(list.lockedItems.isEmpty)
    }
    
    @Test func onlyWhatTheUserOwesAsksForMoneyEachMonth() throws {
        let usage = try Usage.premium()
        _ = try usage.debt("Кредит", 40_000, due: "2027-03-28", minutesAgo: 2)
        _ = try usage.debt("Саша", 40_000, kind: .lent, due: "2027-03-28", minutesAgo: 1)
        let sides = usage.run { DebtListViewModel() }.openSides
        
        #expect(sides.map(\.needText) == [PaceFormatter().need([10_000], code: "RUB"), nil])
    }
    
    @Test(arguments: DebtKind.allCases)
    func theDayAfterTheDueDateADebtIsOverdue(kind: DebtKind) throws {
        let usage = try Usage()
        _ = try usage.debt("Саша", 5_000, kind: kind, due: "2026-11-28")
        let list = usage.run { DebtListViewModel() }
        let side = try #require(list.openSides.first)
        
        #expect(side.items.map(\.status) == [.repaying])
        
        usage.run(at: Fixture.moment("2026-11-29", 9)) { list.refreshToday() }
        
        #expect(side.items.map(\.status) == [.overdue])
        #expect(side.needText == nil)
    }
    
    @Test func aDebtMovedToTheOtherSideTakesItsRepaymentsAlong() throws {
        let usage = try Usage()
        var loan = try usage.debt("Саша", 5_000, repaid: 1_000)
        let list = usage.run { DebtListViewModel() }
        
        #expect(list.openSides.map(\.kind) == [.borrowed])
        
        loan.kind = .lent
        try usage.debts.save(loan)
        
        #expect(list.openSides.map(\.kind) == [.lent])
        #expect(list.openSides.flatMap(\.items).map(\.leftAmount) == [4_000])
    }
    
    @Test func repaidDebtsOfBothSidesFollowTheDayAndNameTheirSide() throws {
        let usage = try Usage.premium()
        let card = try usage.debt("Карта", 500, repaid: 500, minutesAgo: 2)
        let loan = try usage.debt("Саша", 1_000, kind: .lent, repaid: 400, minutesAgo: 1)
        let list = usage.run { DebtListViewModel() }
        
        #expect(list.repaidItems.map(\.debt.name) == ["Карта"])
        
        try usage.debts.save(DebtPayment(debtID: loan.id, amount: 600, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
        
        #expect(list.repaidItems.map(\.debt.name) == ["Саша", "Карта"])
        #expect(list.repaidItems.map(\.subtitle) == [DebtKind.lent, .borrowed].map { $0.title + "\n" + L10n("Debts.repaid") })
        
        try usage.debts.delete(card)
        
        #expect(list.repaidItems.map(\.subtitle) == [DebtKind.lent.title + "\n" + L10n("Debts.repaid")])
        
        _ = try usage.debt("Аня", 4_000, kind: .lent)
        
        #expect(list.repaidItems.map(\.subtitle) == [L10n("Debts.repaid")])
    }
    
    @Test func aChosenShareFiltersOnlyItsSide() throws {
        let usage = try Usage.premium()
        let loan = try usage.debt("Ипотека", 100_000, minutesAgo: 5)
        _ = try usage.debt("Карта", 20_000, minutesAgo: 4)
        _ = try usage.debt("Саша", 5_000, kind: .lent, minutesAgo: 3)
        _ = try usage.debt("Аня", 4_000, kind: .lent, minutesAgo: 2)
        _ = try usage.debt("Залог", 500, repaid: 500, minutesAgo: 1)
        let list = usage.run { DebtListViewModel() }
        let sides = list.openSides
        
        sides[0].focus.id = loan.id.uuidString
        
        #expect(sides.map { $0.items.map(\.debt.name) } == [["Ипотека"], ["Саша", "Аня"]])
        #expect(sides.map(\.header.amount) == [100_000, 9_000].map { money.roundedStrings($0, code: "RUB") })
        #expect(list.repaidItems.isEmpty)
        
        list.clearFocus()
        
        #expect(list.repaidItems.count == 1)
    }
    
    @Test func aNewDebtClearsTheFocusOnlyOnItsSide() throws {
        let usage = try Usage.premium()
        let loan = try usage.debt("Ипотека", 100_000, minutesAgo: 4)
        _ = try usage.debt("Карта", 20_000, minutesAgo: 3)
        let sasha = try usage.debt("Саша", 5_000, kind: .lent, minutesAgo: 2)
        _ = try usage.debt("Аня", 4_000, kind: .lent, minutesAgo: 1)
        let list = usage.run { DebtListViewModel() }
        let sides = list.openSides
        sides[0].focus.id = loan.id.uuidString
        sides[1].focus.id = sasha.id.uuidString
        
        let deposit = try usage.debt("Залог", 3_000, kind: .lent)
        list.revealLastAdded()
        
        #expect(list.lastAddedDebt == deposit)
        #expect(sides.map(\.focus.id) == [loan.id.uuidString, nil])
        #expect(sides[1].items.count == 3)
    }
}
