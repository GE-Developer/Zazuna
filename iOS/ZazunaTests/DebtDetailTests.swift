//
//  DebtDetailTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DebtDetailTests {
    @Test func aRepaidDebtNamesTheDayItWasPaidOff() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 9_000, repaid: 4_000)
        
        try usage.run {
            let screen = DebtDetailViewModel(debt: loan)
            let formatters = Formatters.current
            
            #expect(!screen.isRepaid)
            #expect(screen.footerText == String(format: L10n("Debts.repaid.amount"), formatters.money.trimmedStrings(4_000, code: "RUB").full))
            
            try usage.debts.save(DebtPayment(debtID: loan.id, amount: 5_000, currencyCode: "RUB", day: Fixture.day("2026-11-20")))
            
            #expect(screen.isRepaid)
            #expect(screen.footerText == String(format: L10n("Debts.repaid.on"), formatters.incomeDates.dayText(Fixture.day("2026-11-20"), today: Usage.now)))
        }
    }
    
    @Test func anOpenScreenTurnsOverdueTheMorningAfterTheDueDate() throws {
        let usage = try Usage()
        var loan = Debt(name: "Кредит", amount: 9_000, currencyCode: "RUB")
        loan.dueDate = Usage.today
        try usage.debts.save(loan)
        let screen = usage.run { DebtDetailViewModel(debt: loan) }
        
        #expect(!screen.isOverdue)
        
        usage.run(at: Fixture.moment("2026-11-29", 0.5)) { screen.refreshToday() }
        
        #expect(screen.isOverdue)
        #expect(screen.dueLine == L10n("Goals.overdue"))
    }
    
    @Test func theScreenSpeaksInTheWordsOfItsSide() throws {
        let usage = try Usage()
        let loan = try usage.debt("Саша", 12_000, kind: .lent, due: "2027-11-28")
        
        try usage.run {
            let screen = DebtDetailViewModel(debt: loan)
            
            #expect(screen.title == DebtKind.lent.title)
            #expect(screen.leftTitle == L10n("Debts.Lent.left"))
            #expect(screen.emptyMessage == L10n("Debts.Lent.Payments.Empty.message"))
            #expect(screen.footerText == nil)
            
            var moved = loan
            moved.kind = .borrowed
            try usage.debts.save(moved)
            
            #expect(screen.title == DebtKind.borrowed.title)
            #expect(screen.leftTitle == L10n("Debts.left"))
            #expect(screen.emptyMessage == L10n("Debts.Payments.Empty.message"))
            #expect(screen.footerText == PaceFormatter().monthly(1_000, code: "RUB"))
        }
    }
    
    @Test func aRepaymentOpensItsFormAndADeletedDebtClosesTheScreen() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 9_000, repaid: 4_000)
        let repayment = try #require(usage.debts.payments(of: loan.id).first)
        
        try usage.run {
            let screen = DebtDetailViewModel(debt: loan)
            screen.open(try #require(screen.groups.first?.items.first))
            
            #expect(usage.router.debtPaymentForm == repayment)
            #expect(!screen.isDeleted)
            
            try usage.debts.delete(loan)
            
            #expect(screen.isDeleted)
            #expect(!screen.hasPayments)
            #expect(screen.debt.name == "Кредит")
        }
    }
}
