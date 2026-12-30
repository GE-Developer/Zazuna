//
//  PaymentFormTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct PaymentFormTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    @Test func aNewPaymentIsSavedTrimmedAndItsSegmentOpens() throws {
        let usage = try Usage()
        let draft = Fixture.payment(name: "  ", kind: .expense, amount: nil, first: "2026-11-01")
        let form = usage.run { PaymentFormViewModel(payment: draft, isNew: true) }
        
        #expect(!form.canSave)
        #expect(!usage.run { form.save() })
        #expect(usage.payments.payments.isEmpty)
        
        form.payment.name = "  Аренда "
        form.amount.fill(45_000)
        let isSaved = usage.run { form.save() }
        let stored = try #require(usage.payments.payment(id: draft.id))
        
        #expect(isSaved)
        #expect(stored.name == "Аренда")
        #expect(stored.amount == Decimal(45_000))
        #expect(usage.router.segment == .bills)
    }
    
    @Test func theThirdPaymentWaitsForPremium() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-12-15", minutesAgo: 2)
        _ = try usage.payment("Аренда", 45_000, kind: .expense, first: "2026-01-01", minutesAgo: 1)
        let form = usage.run { PaymentFormViewModel(payment: Fixture.payment(name: "Spotify"), isNew: true) }
        let edit = usage.run { PaymentFormViewModel(payment: netflix, isNew: false) }
        edit.payment.name = "Netflix 4K"
        
        #expect(!usage.run { form.save() })
        #expect(form.paywall == .limit)
        #expect(usage.run { edit.save() })
        #expect(edit.paywall == nil)
        #expect(usage.payments.payments.map(\.name) == ["Netflix 4K", "Аренда"])
        
        usage.purchases.testTier = .premium
        
        #expect(usage.run { form.save() })
        #expect(usage.payments.payments.map(\.name) == ["Netflix 4K", "Аренда", "Spotify"])
    }
    
    @Test func aNewPriceAsksWhatToDoWithTheChargesAlreadyMade() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-09-15")
        let form = usage.run { PaymentFormViewModel(payment: netflix, isNew: false) }
        form.amount.fill(150)
        
        #expect(!usage.run { form.save() })
        #expect(form.isShowingPriceQuestion)
        #expect(!form.isShowingCurrencyQuestion)
        #expect(usage.payments.payment(id: netflix.id)?.amount == Decimal(100))
        
        #expect(usage.run { form.save(keepingOldPrice: true) })
        
        let stored = try #require(usage.payments.payment(id: netflix.id))
        
        #expect(stored.amount == Decimal(150))
        #expect(stored.price(on: Fixture.day("2026-10-15")) == Decimal(100))
        #expect(stored.price(on: Fixture.day("2026-12-15")) == Decimal(150))
        
        let correction = usage.run { PaymentFormViewModel(payment: stored, isNew: false) }
        correction.amount.fill(120)
        
        #expect(usage.run { correction.save(keepingOldPrice: false) })
        #expect(usage.payments.payment(id: netflix.id)?.price(on: Fixture.day("2026-10-15")) == Decimal(120))
    }
    
    @Test func aPriceWithoutChargesChangesAtOnce() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-12-15")
        let form = usage.run { PaymentFormViewModel(payment: netflix, isNew: false) }
        form.amount.fill(150)
        
        #expect(usage.run { form.save() })
        #expect(!form.isShowingPriceQuestion)
        #expect(usage.payments.payment(id: netflix.id)?.amount == Decimal(150))
    }
    
    @Test func aNewCurrencyIsSavedOnlyAfterTheWarning() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-09-15")
        try usage.payments.setPaidAmount(90, on: Fixture.day("2026-10-15"), of: netflix.id)
        let marked = try #require(usage.payments.payment(id: netflix.id))
        let form = usage.run { PaymentFormViewModel(payment: marked, isNew: false) }
        form.payment.currencyCode = "USD"
        form.amount.fill(5)
        
        #expect(!usage.run { form.save() })
        #expect(form.isShowingCurrencyQuestion)
        #expect(!form.isShowingPriceQuestion)
        #expect(usage.payments.payments == [marked])
        
        #expect(usage.run { form.confirmCurrency() })
        
        let stored = try #require(usage.payments.payment(id: netflix.id))
        
        #expect(stored.currencyCode == "USD")
        #expect(stored.amount == Decimal(5))
        #expect(stored.paidAmounts.isEmpty)
    }
    
    @Test func aProposalIsComparedWithTheStoredPayment() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-09-15")
        var proposal = netflix
        proposal.amount = 150
        let form = usage.run { PaymentFormViewModel(payment: proposal, original: netflix, isNew: false) }
        let untouched = usage.run { PaymentFormViewModel(payment: netflix, isNew: false) }
        
        #expect(form.hasChanges)
        #expect(!untouched.hasChanges)
        #expect(!usage.run { form.save() })
        #expect(form.isShowingPriceQuestion)
    }
    
    @Test func theEndDateFollowsTheStartUntilItIsChosen() throws {
        let form = try Usage().run { PaymentFormViewModel(payment: Fixture.payment(first: "2026-01-15"), isNew: true) }
        form.hasEndDate = true
        
        #expect(form.payment.lastBillDate == Fixture.day("2026-12-15"))
        
        form.firstBillDate = Fixture.day("2026-02-10")
        
        #expect(form.payment.lastBillDate == Fixture.day("2027-01-10"))
        
        form.lastBillDate = Fixture.day("2026-08-10")
        form.firstBillDate = Fixture.day("2026-03-10")
        
        #expect(form.payment.lastBillDate == Fixture.day("2026-08-10"))
        
        form.firstBillDate = Fixture.day("2026-09-10")
        
        #expect(form.payment.lastBillDate == Fixture.day("2027-08-10"))
        
        form.cycle = .quarterly
        
        #expect(form.payment.lastBillDate == Fixture.day("2027-06-10"))
        
        form.hasEndDate = false
        
        #expect(form.payment.lastBillDate == nil)
        #expect(form.endDateSummary == nil)
    }
    
    @Test func theEndDateSummaryCountsThePaymentsAndTheirTotal() throws {
        let draft = Fixture.payment(amount: 100, first: "2026-01-15", last: "2026-03-15")
        let form = try Usage().run { PaymentFormViewModel(payment: draft, isNew: true) }
        let count = 3
        let payments = L10n("\(count) PaymentForm.payments")
        let total = money.trimmedStrings(Decimal(300), code: "RUB").full
        
        #expect(form.endDateSummary == String(format: L10n("PaymentForm.endSummary"), payments, total))
        
        form.amount.text = ""
        
        #expect(form.endDateSummary == payments)
    }
    
    @Test func categoriesOfTheKindStartWithTheLastUsedOne() throws {
        let usage = try Usage()
        let categories = usage.categories.categories(of: .expense)
        var rent = Fixture.payment(name: "Аренда", kind: .expense)
        rent.categoryID = categories[4].id
        try usage.payments.save(rent)
        let form = usage.run { PaymentFormViewModel(payment: Fixture.payment(kind: .expense), isNew: true) }
        
        #expect(form.categories.first == categories[4])
        #expect(Set(form.categories) == Set(categories))
    }
    
    @Test func theFirstIconStaysInTheListAfterAnotherIsChosen() throws {
        let photo = PaymentIcon.image(url: "https://example.com/icon.png")
        var payment = Fixture.payment(name: "Кружок")
        let plain = try Usage().run { PaymentFormViewModel(payment: payment, isNew: true) }
        payment.icon = photo
        let form = try Usage().run { PaymentFormViewModel(payment: payment, isNew: false) }
        form.payment.icon = .letter
        
        #expect(!plain.hasIconSuggestions)
        #expect(form.iconSuggestions.map(\.icon) == [.letter, photo])
        
        plain.payment.icon = photo
        
        #expect(plain.iconSuggestions.map(\.icon) == [.letter, photo])
    }
    
    @Test func theFormClosesWhenItsPaymentIsDeletedElsewhere() throws {
        let usage = try Usage()
        let netflix = try usage.payment("Netflix", 100, first: "2026-09-15")
        let edit = usage.run { PaymentFormViewModel(payment: netflix, isNew: false) }
        let new = usage.run { PaymentFormViewModel(payment: Fixture.payment(name: "Spotify"), isNew: true) }
        
        #expect(!edit.isDeleted)
        
        try usage.payments.delete(netflix)
        
        #expect(edit.isDeleted)
        #expect(!new.isDeleted)
    }
}
