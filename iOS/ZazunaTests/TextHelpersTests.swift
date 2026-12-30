//
//  TextHelpersTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct TextHelpersTests {
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private var dates: IncomeDateFormatter {
        Formatters.current.incomeDates
    }
    
    private let pace = PaceFormatter()
    private let today = Fixture.day("2026-11-28")
    private let deadline = Fixture.day("2027-05-01")
    
    @Test func paceLineJoinsTheMonthlyAmountAndTheDueDay() {
        let monthly = String(format: L10n("Goals.monthly"), money.roundedStrings(10_000, code: "RUB").full)
        let due = String(format: L10n("Goals.by"), dates.dayText(deadline, today: today))
        
        #expect(pace.monthly(10_000, code: "RUB") == monthly)
        #expect(pace.due(deadline, today: today) == due)
        #expect(pace.line(monthly: 10_000, code: "RUB", due: deadline, today: today) == String(format: L10n("Goals.pace"), monthly, due))
        #expect(pace.line(monthly: 10_000, code: "RUB", due: nil, today: today) == monthly)
        #expect(pace.line(monthly: nil, code: "RUB", due: deadline, today: today) == due)
        #expect(pace.line(monthly: nil, code: "RUB", due: nil, today: today) == nil)
    }
    
    @Test func needIsTheRoundedSumAndNothingWithoutNeeds() {
        #expect(pace.need([], code: "RUB") == nil)
        #expect(pace.need([1_000, 2_500], code: "RUB") == String(format: L10n("Goals.need"), money.roundedStrings(3_500, code: "RUB").full))
    }
    
    @Test func summaryAddsTheMonthlyLineOnlyWhenThereIsOne() {
        let months = L10n("\(6) Goals.months")
        
        #expect(pace.summary(months: 6, monthly: nil, code: "RUB") == months)
        #expect(pace.summary(months: 6, monthly: 10_000, code: "RUB") == months + "\n" + pace.monthly(10_000, code: "RUB"))
    }
    
    @Test func noteBecomesOneLineAndSpacesStopBreaking() {
        #expect("a\nb\r\nc".singleLine == "a b c")
        #expect("12 мая 2027".unbroken == "12\u{00A0}мая\u{00A0}2027")
    }
    
    @Test func theSearchKeyKeepsOnlyLettersAndDigits() {
        #expect("  Кафе «Café», 12-B".searchKey == "кафеcafe12b")
        #expect("NETFLIX.COM".searchKey == "Netflix com".searchKey)
        #expect("— …".searchKey.isEmpty)
    }
    
    @Test func convertedTextIsRoundedOrSaysThereIsNoRate() throws {
        let amount = try #require(Decimal(string: "1234.56"))
        
        #expect(money.convertedText(nil, code: "RUB") == L10n("Assets.noRate"))
        #expect(money.convertedText(amount, code: "RUB") == String(format: L10n("Assets.converted"), money.strings(amount, code: "RUB").rounded))
    }
    
    @Test func missingConversionIsCountedAsExcluded() {
        var summary = CostSummary()
        
        summary.add(converted: nil)
        summary.add(converted: 5)
        
        #expect(summary == CostSummary(amount: 5, excludedCount: 1))
        #expect(CostSummary.excludedText(count: 0) == nil)
        #expect(CostSummary.excludedText(count: 2) == CostSummary(excludedCount: 2).excludedText)
    }
    
    @Test func pausedItemsOfferToResumeAndKnowWhenThePauseStarted() {
        let active = Fixture.plan()
        let paused = Fixture.plan(paused: "2026-10-01")
        var resumed = Fixture.payment()
        resumed.togglePause(today: Fixture.day("2026-10-01"))
        resumed.togglePause(today: Fixture.day("2026-10-20"))
        
        #expect(active.activityTitle == L10n("PaymentDetail.markInactive"))
        #expect(paused.activityTitle == L10n("PaymentDetail.markActive"))
        #expect(resumed.activityTitle == L10n("PaymentDetail.markInactive"))
        #expect(active.pausedSince == nil)
        #expect(paused.pausedSince == Fixture.day("2026-10-01"))
        #expect(resumed.pausedSince == nil)
    }
    
    @Test func planTitlesKeepThePaywallTexts() {
        #expect(PremiumPeriod.month.title == L10n("Paywall.plan.monthly"))
        #expect(PremiumPeriod.year.title == L10n("Paywall.plan.yearly"))
        #expect(PremiumPeriod.lifetime.title == L10n("Paywall.plan.lifetime"))
    }
    
    @Test func headerFooterNotesOnlyMissingRates() {
        let summary = CostSummary(excludedCount: 2)
        
        #expect(summary.footerNotes == [String(format: L10n("Payments.Cost.excluded"), 2)])
        #expect(CostSummary().footerNotes.isEmpty)
    }
}
