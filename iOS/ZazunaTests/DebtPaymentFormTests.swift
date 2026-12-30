//
//  DebtPaymentFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DebtPaymentFormTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func aRepaymentIsSavedInTheDebtCurrencyOnItsDay() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 1_000, code: "USD")
        let draft = DebtPayment(debtID: loan.id, currencyCode: "RUB", day: Fixture.moment("2026-11-20", 18), note: " Досрочно ")
        let form = usage.run { DebtPaymentFormViewModel(payment: draft) }
        
        #expect(!form.canSave)
        
        form.amount.fill(250)
        
        #expect(form.subtitle == "Кредит")
        #expect(usage.run { form.previewItem.leftAmount } == Decimal(750))
        #expect(usage.run { form.save() })
        
        let stored = try #require(usage.debts.payment(id: draft.id))
        
        #expect(stored.amount == Decimal(250))
        #expect(stored.currencyCode == "USD")
        #expect(stored.day == Fixture.day("2026-11-20"))
        #expect(stored.note == "Досрочно")
    }
    
    @Test func aRepaymentCannotBeMoreThanWhatIsLeft() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 1_000, repaid: 600)
        let form = usage.run { DebtPaymentFormViewModel(payment: DebtPayment(debtID: loan.id, currencyCode: "RUB")) }
        form.amount.fill(401)
        let left = money.trimmedStrings(Decimal(400), code: "RUB").full
        
        #expect(!form.canSave)
        #expect(form.hint == String(format: L10n("Debts.payment.over"), left))
        
        form.amount.fill(400)
        
        #expect(form.canSave)
        #expect(form.hint == nil)
    }
    
    @Test func aRepaymentOfMoneyLentNamesItsSideAndItsLimit() throws {
        let usage = try Usage()
        let loan = try usage.debt("Саша", 1_000, kind: .lent, repaid: 600)
        let form = usage.run { DebtPaymentFormViewModel(payment: DebtPayment(debtID: loan.id, currencyCode: "RUB")) }
        let left = money.trimmedStrings(Decimal(400), code: "RUB").full
        
        #expect(usage.run { form.previewItem.subtitle } == DebtKind.lent.title + "\n" + L10n("Debts.due.none"))
        
        form.amount.fill(401)
        
        #expect(!form.canSave)
        #expect(form.hint == String(format: L10n("Debts.Lent.payment.over"), left))
    }
    
    @Test func anEditedRepaymentIsNotCountedTwice() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 1_000, repaid: 600)
        let repayment = try #require(usage.debts.payments(of: loan.id).first)
        let form = usage.run { DebtPaymentFormViewModel(payment: repayment) }
        
        #expect(!form.isNew)
        #expect(!form.hasChanges)
        #expect(form.canSave)
        
        form.amount.fill(1_000)
        
        #expect(form.canSave)
        #expect(usage.run { form.previewItem.leftAmount } == Decimal(0))
        
        form.amount.fill(1_001)
        
        #expect(!form.canSave)
    }
    
    @Test func reopeningARepaidDebtWaitsForPremium() throws {
        let usage = try Usage()
        let old = try usage.debt("Старый", 1_000, repaid: 1_000, minutesAgo: 1)
        _ = try usage.debt("Текущий", 5_000)
        let repayment = try #require(usage.debts.payments(of: old.id).first)
        let form = usage.run { DebtPaymentFormViewModel(payment: repayment) }
        form.amount.fill(500)
        
        #expect(!usage.run { form.save() })
        #expect(form.actions.paywall == .debtLimit)
        #expect(usage.debts.repaid(of: old.id) == Decimal(1_000))
        
        form.actions.paywall = nil
        
        #expect(!usage.run { form.actions.delete(repayment) })
        #expect(form.actions.paywall == .debtLimit)
        #expect(usage.debts.repaid(of: old.id) == Decimal(1_000))
        
        usage.purchases.testTier = .premium
        
        #expect(usage.run { form.save() })
        #expect(usage.debts.repaid(of: old.id) == Decimal(500))
    }
    
    @Test func theFormClosesWithItsRepaymentOrItsDebt() throws {
        let usage = try Usage()
        let loan = try usage.debt("Кредит", 1_000, repaid: 600)
        let repayment = try #require(usage.debts.payments(of: loan.id).first)
        let edit = usage.run { DebtPaymentFormViewModel(payment: repayment) }
        let new = usage.run { DebtPaymentFormViewModel(payment: DebtPayment(debtID: loan.id, currencyCode: "RUB")) }
        
        #expect(!edit.isDeleted)
        #expect(!new.isDeleted)
        
        try usage.debts.delete(repayment)
        
        #expect(edit.isDeleted)
        #expect(!new.isDeleted)
        
        try usage.debts.delete(loan)
        
        #expect(new.isDeleted)
    }
}
