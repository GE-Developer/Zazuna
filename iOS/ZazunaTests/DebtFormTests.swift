//
//  DebtFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct DebtFormTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func aNewDebtIsSavedWithItsFirstRepayment() throws {
        let usage = try Usage()
        let form = usage.run { DebtFormViewModel(debt: Debt(currencyCode: "RUB")) }
        form.debt.name = " Ипотека "
        
        #expect(form.isNew)
        #expect(!form.canSave)
        
        form.amount.fill(100_000)
        form.initial.fill(20_000)
        
        #expect(usage.run { form.previewItem.leftAmount } == Decimal(80_000))
        #expect(usage.run { form.save() })
        
        let stored = try #require(usage.debts.activeDebts.first)
        
        #expect(stored.name == "Ипотека")
        #expect(stored.amount == Decimal(100_000))
        #expect(usage.debts.repaid(of: stored.id) == Decimal(20_000))
    }
    
    @Test func theFirstRepaymentCannotBeMoreThanTheDebt() throws {
        let form = try Usage().run { DebtFormViewModel(debt: Debt(name: "Ипотека", amount: 100_000, currencyCode: "RUB"), saved: 100_001) }
        
        #expect(!form.canSave)
        #expect(form.initialHint == L10n("Debts.initial.over"))
        
        form.initial.fill(100_000)
        
        #expect(form.canSave)
        #expect(form.initialHint == nil)
    }
    
    @Test func theAmountCannotDropBelowWhatIsRepaid() throws {
        let usage = try Usage()
        let loan = try usage.debt("Ипотека", 100_000, repaid: 30_000)
        let form = usage.run { DebtFormViewModel(debt: loan) }
        form.amount.fill(29_999)
        let repaid = money.trimmedStrings(Decimal(30_000), code: "RUB").full
        
        #expect(!form.canSave)
        #expect(form.amountHint == String(format: L10n("Debts.amount.below"), repaid))
        
        form.amount.fill(30_000)
        
        #expect(form.canSave)
        #expect(form.amountHint == nil)
    }
    
    @Test func onlyADebtWithoutRepaymentsCanChangeItsCurrency() throws {
        let usage = try Usage()
        usage.purchases.testTier = .premium
        let loan = try usage.debt("Ипотека", 100_000, repaid: 30_000, minutesAgo: 1)
        let card = try usage.debt("Карта", 5_000)
        var proposal = loan
        proposal.currencyCode = "USD"
        let repaid = usage.run { DebtFormViewModel(debt: proposal) }
        let untouched = usage.run { DebtFormViewModel(debt: card) }
        
        #expect(!repaid.isCurrencyEditable)
        #expect(repaid.debt.currencyCode == "RUB")
        #expect(untouched.isCurrencyEditable)
    }
    
    @Test func theSecondOpenDebtWaitsForPremium() throws {
        let usage = try Usage()
        _ = try usage.debt("Ипотека", 100_000)
        let form = usage.run { DebtFormViewModel(debt: Debt(name: "Карта", amount: 5_000, currencyCode: "RUB")) }
        
        #expect(!usage.run { form.save() })
        #expect(form.paywall == .debtLimit)
        #expect(try usage.stack.count(of: DebtEntity.self) == 1)
        
        usage.purchases.testTier = .premium
        
        #expect(usage.run { form.save() })
        #expect(usage.debts.activeDebts.map(\.name) == ["Ипотека", "Карта"])
    }
    
    @Test func raisingARepaidDebtWaitsForPremiumButRenamingItDoesNot() throws {
        let usage = try Usage()
        let old = try usage.debt("Старый", 1_000, repaid: 1_000, minutesAgo: 1)
        _ = try usage.debt("Текущий", 5_000)
        let form = usage.run { DebtFormViewModel(debt: old) }
        form.amount.fill(2_000)
        
        #expect(!usage.run { form.save() })
        #expect(form.paywall == .debtLimit)
        #expect(usage.debts.debt(id: old.id)?.amount == Decimal(1_000))
        
        form.paywall = nil
        form.amount.fill(1_000)
        form.debt.name = "Закрытый"
        
        #expect(usage.run { form.save() })
        #expect(form.paywall == nil)
        #expect(usage.debts.debt(id: old.id)?.name == "Закрытый")
    }
    
    @Test func theDueDateStartsAYearAheadAndSetsTheMonthlyPace() throws {
        let usage = try Usage()
        let form = usage.run { DebtFormViewModel(debt: Debt(name: "Ипотека", amount: 130_000, currencyCode: "RUB"), saved: 10_000) }
        
        #expect(usage.run { form.dueSummary } == nil)
        
        usage.run { form.hasDueDate = true }
        
        #expect(form.debt.dueDate == Fixture.day("2027-11-28"))
        #expect(usage.run { form.dueSummary } == PaceFormatter().summary(months: 12, monthly: 10_000, code: "RUB"))
        
        form.dueDate = Fixture.moment("2027-02-10", 18)
        
        #expect(form.debt.dueDate == Fixture.day("2027-02-10"))
        #expect(usage.run { form.dueSummary } == PaceFormatter().summary(months: 3, monthly: 40_000, code: "RUB"))
        
        form.hasDueDate = false
        
        #expect(form.debt.dueDate == nil)
    }
    
    @Test func moneyLentHasATermButNoMonthlyPace() throws {
        let usage = try Usage()
        let form = usage.run { DebtFormViewModel(debt: Debt(name: "Саша", kind: .lent, category: .personal, amount: 120_000, currencyCode: "RUB")) }
        usage.run { form.hasDueDate = true }
        
        #expect(usage.run { form.dueSummary } == PaceFormatter().summary(months: 12, monthly: nil, code: "RUB"))
    }
    
    @Test func theSideOfANewDebtBringsItsUsualCategory() throws {
        let form = try Usage().run { DebtFormViewModel(debt: Debt(currencyCode: "RUB")) }
        
        #expect(form.kind == .borrowed)
        #expect(form.category == .loan)
        
        form.kind = .lent
        #expect(form.category == .personal)
        
        form.kind = .borrowed
        #expect(form.category == .loan)
        #expect(!form.hasChanges)
        
        form.category = .card
        form.kind = .lent
        #expect(form.category == .other)
        
        form.kind = .borrowed
        #expect(form.category == .card)
    }
    
    @Test func theOtherSideKeepsEverythingButACategoryItDoesNotHave() throws {
        let usage = try Usage()
        var loan = Debt(name: "Саша", category: .mortgage, amount: 1_000, currencyCode: "USD")
        loan.dueDate = Fixture.day("2027-05-01")
        loan.note = "Расписка"
        try usage.debts.save(loan, initial: DebtPayment(debtID: loan.id, amount: 400, currencyCode: "USD", day: Usage.today))
        let form = usage.run { DebtFormViewModel(debt: loan) }
        
        form.kind = .lent
        
        #expect(form.category == .other)
        #expect(form.categories == DebtCategory.choices(for: .lent))
        
        form.kind = .borrowed
        
        #expect(form.category == .mortgage)
        #expect(!form.hasChanges)
        
        form.category = .personal
        form.kind = .lent
        
        #expect(usage.run { form.save() })
        
        var moved = loan
        moved.kind = .lent
        moved.category = .personal
        
        #expect(usage.debts.debt(id: loan.id) == moved)
        #expect(usage.debts.repaid(of: loan.id) == Decimal(400))
    }
    
    @Test func theFormClosesWhenItsDebtIsDeletedElsewhere() throws {
        let usage = try Usage()
        let loan = try usage.debt("Ипотека", 100_000)
        let form = usage.run { DebtFormViewModel(debt: loan) }
        
        #expect(!form.isNew)
        #expect(!form.isDeleted)
        
        try usage.debts.delete(loan)
        
        #expect(form.isDeleted)
    }
}
