//
//  BalanceEditorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct BalanceEditorTests {
    private let editor = BalanceEditor(calendar: Fixture.calendar)
    
    private func newDraft(isStart: Bool = false, amount: Decimal? = nil, code: String = "RUB", computed: Decimal? = nil) -> BalanceDraft {
        BalanceDraft(id: UUID(), record: nil, isStart: isStart, amount: amount, currencyCode: code, computed: computed, isApproximate: false)
    }
    
    private func editDraft(of record: BalanceRecord, isStart: Bool = false, computed: Decimal? = nil) -> BalanceDraft {
        BalanceDraft(id: record.id, record: record, isStart: isStart, amount: record.amount, currencyCode: record.currencyCode, computed: computed, isApproximate: false)
    }
    
    private func difference(of draft: BalanceDraft, _ amount: Decimal?, isNegative: Bool = false, code: String = "RUB") -> Decimal? {
        editor.difference(of: draft, amount: amount, isNegative: isNegative, currencyCode: code, baseCode: "RUB") { value, source in
            Fixture.exchange(value, source, "RUB")
        }
    }
    
    @Test func newRecordTakesItsDayAndMomentFromOneNow() {
        let now = Fixture.moment("2026-12-14", 23 + 59 / 60 + 59 / 3_600)
        let draft = newDraft(isStart: true)
        let record = editor.record(from: draft, amount: 50_000, isNegative: false, currencyCode: "GEL", now: now)
        
        #expect(record == BalanceRecord(id: draft.id, amount: 50_000, currencyCode: "GEL", day: Fixture.day("2026-12-14"), createdAt: now))
        #expect(Fixture.calendar.dayString(from: record.day) == Fixture.calendar.dayString(from: record.createdAt))
        #expect(editor.record(from: newDraft(amount: 49_900, computed: 49_900), amount: 49_900, isNegative: false, currencyCode: "RUB", now: now).day == Fixture.day("2026-12-14"))
    }
    
    @Test func editKeepsIdDayAndMoment() {
        let original = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-12-01", 9.5), calendar: Fixture.calendar)
        let edited = editor.record(from: editDraft(of: original, isStart: true), amount: 300, isNegative: true, currencyCode: "USD", now: Fixture.moment("2026-12-14", 18))
        
        #expect(edited == BalanceRecord(id: original.id, amount: -300, currencyCode: "USD", day: original.day, createdAt: original.createdAt))
        #expect(edited.day == Fixture.day("2026-12-01"))
        #expect(edited.createdAt == Fixture.moment("2026-12-01", 9.5))
    }
    
    @Test func minusZeroSavesAsZero() {
        let zero = editor.signed(0, isNegative: true)
        let record = editor.record(from: newDraft(isStart: true), amount: 0, isNegative: true, currencyCode: "RUB", now: Fixture.moment("2026-12-14", 10))
        
        #expect(zero == Decimal(0))
        #expect(!zero.isSignMinus)
        #expect(record.amount == Decimal(0))
        #expect(!record.amount.isSignMinus)
        #expect("\(record.amount)" == "0")
    }
    
    @Test func negativeSignMakesTheAmountNegative() throws {
        let typed = try #require(Decimal(string: "1250.5"))
        let negative = try #require(Decimal(string: "-1250.5"))
        let record = editor.record(from: newDraft(isStart: true), amount: typed, isNegative: true, currencyCode: "GEL", now: Fixture.moment("2026-12-14", 10))
        
        #expect(editor.signed(1_250, isNegative: true) == Decimal(-1_250))
        #expect(editor.signed(1_250, isNegative: false) == Decimal(1_250))
        #expect(record.amount == negative)
        #expect(record.currencyCode == "GEL")
    }
    
    @Test func differenceIsTypedMinusTheRoundedComputedSum() throws {
        let adjustment = newDraft(amount: 49_900, computed: 49_900)
        let third = try #require(Decimal(string: "3.33"))
        let converted = editor.difference(of: newDraft(amount: 30, computed: 30), amount: 100, isNegative: false, currencyCode: "GEL", baseCode: "RUB") { amount, _ in
            amount / 3
        }
        
        #expect(difference(of: adjustment, 48_500) == Decimal(48_500 - 49_900))
        #expect(difference(of: adjustment, 50_000) == Decimal(50_000 - 49_900))
        #expect(difference(of: newDraft(amount: -1_500, computed: -1_500), 2_000, isNegative: true) == Decimal(-2_000 + 1_500))
        #expect(converted == third)
    }
    
    @Test func untouchedPrefillHasAZeroDifference() throws {
        let cents = try #require(Decimal(string: "49900.45"))
        let positive = newDraft(amount: cents, computed: cents)
        let negative = newDraft(amount: -2_300, computed: -2_300)
        
        #expect(difference(of: positive, cents) == Decimal(0))
        #expect(difference(of: negative, 2_300, isNegative: true) == Decimal(0))
        #expect(difference(of: newDraft(amount: 0, computed: 0), 0, isNegative: true) == Decimal(0))
    }
    
    @Test func differenceIsNilForTheStartEditsAndAnEmptyField() {
        let record = BalanceRecord(amount: 48_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        
        #expect(difference(of: newDraft(isStart: true), 50_000) == nil)
        #expect(difference(of: newDraft(isStart: true, computed: 50_000), 50_000) == nil)
        #expect(difference(of: editDraft(of: record, computed: 49_000), 48_000) == nil)
        #expect(difference(of: editDraft(of: record, isStart: true, computed: 49_000), 48_000) == nil)
        #expect(difference(of: newDraft(amount: 49_900, computed: 49_900), nil) == nil)
        #expect(difference(of: newDraft(amount: nil, computed: nil), 49_900) == nil)
    }
    
    @Test func foreignCurrencyDifferenceUsesTodaysRateOrNil() throws {
        let adjustment = newDraft(amount: 1_000, computed: 1_000)
        let rate = try #require(Decimal(string: "149.87"))
        let yen = editor.difference(of: newDraft(amount: 1_500, code: "JPY", computed: 1_500), amount: 10, isNegative: false, currencyCode: "USD", baseCode: "JPY") { amount, _ in
            amount * rate
        }
        
        #expect(difference(of: adjustment, 10, code: "USD") == Decimal(900 - 1_000))
        #expect(difference(of: adjustment, 10, isNegative: true, code: "USD") == Decimal(-900 - 1_000))
        #expect(difference(of: adjustment, 10, code: "EUR") == Decimal(1_000 - 1_000))
        #expect(difference(of: adjustment, 10, code: "ZZZ") == nil)
        #expect(yen == Decimal(1_499 - 1_500))
    }
    
    @Test func onlyAnUntouchedNewAdjustmentTakesAFreshPrefill() {
        let shown = newDraft(amount: 50_000, computed: 50_000)
        let lower = newDraft(amount: 20_000, computed: 20_000)
        let approximate = BalanceDraft(id: UUID(), record: nil, isStart: false, amount: 50_000, currencyCode: "RUB", computed: 50_000, isApproximate: true)
        let record = BalanceRecord(amount: 50_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        
        #expect(editor.refreshed(shown, with: lower, isUntouched: true) == BalanceDraft(id: shown.id, record: nil, isStart: false, amount: 20_000, currencyCode: "RUB", computed: 20_000, isApproximate: false))
        #expect(editor.refreshed(shown, with: newDraft(amount: -1_500, computed: -1_500), isUntouched: true)?.amount == Decimal(-1_500))
        #expect(editor.refreshed(shown, with: approximate, isUntouched: true)?.isApproximate == true)
        #expect(editor.refreshed(shown, with: newDraft(amount: 50_000, code: "USD", computed: 50_000), isUntouched: true)?.currencyCode == "USD")
        #expect(editor.refreshed(newDraft(amount: nil, computed: nil), with: lower, isUntouched: true)?.amount == Decimal(20_000))
        #expect(editor.refreshed(shown, with: newDraft(amount: 50_000, computed: 50_000), isUntouched: true) == nil)
        #expect(editor.refreshed(shown, with: lower, isUntouched: false) == nil)
        #expect(editor.refreshed(newDraft(isStart: true), with: lower, isUntouched: true) == nil)
        #expect(editor.refreshed(editDraft(of: record), with: lower, isUntouched: true) == nil)
        #expect(editor.refreshed(editDraft(of: record, isStart: true), with: lower, isUntouched: true) == nil)
        #expect(editor.refreshed(shown, with: newDraft(isStart: true), isUntouched: true) == nil)
    }
    
    @Test func proposedAmountSurvivesANewComputedSum() {
        let proposed = newDraft(amount: 47_500, computed: 48_200)
        let latest = BalanceDraft(id: UUID(), record: nil, isStart: false, amount: 48_900, currencyCode: "RUB", computed: 48_900, isApproximate: true)
        let recomputed = editor.recomputed(proposed, with: latest)
        
        #expect(!editor.isPrefill(proposed))
        #expect(recomputed == BalanceDraft(id: proposed.id, record: nil, isStart: false, amount: 47_500, currencyCode: "RUB", computed: 48_900, isApproximate: true))
        #expect(difference(of: recomputed, 47_500) == Decimal(47_500 - 48_900))
    }
    
    @Test func typedAmountKeepsItsCurrencyAndMeasuresAgainstTheNewSum() {
        let prefill = newDraft(amount: 48_200, computed: 48_200)
        let foreign = newDraft(amount: 500, code: "USD", computed: 48_200)
        let latest = newDraft(amount: 48_900, computed: 48_900)
        let typed = editor.recomputed(prefill, with: latest)
        
        #expect(editor.refreshed(prefill, with: latest, isUntouched: false) == nil)
        #expect(typed.amount == Decimal(48_200))
        #expect(typed.computed == Decimal(48_900))
        #expect(difference(of: typed, 50_000) == Decimal(50_000 - 48_900))
        #expect(!editor.isPrefill(foreign))
        #expect(editor.recomputed(foreign, with: latest).currencyCode == "USD")
        #expect(editor.recomputed(foreign, with: latest).amount == Decimal(500))
    }
    
    @Test func untouchedPrefillStillTakesTheNewSum() {
        let prefill = newDraft(amount: 48_200, computed: 48_200)
        let latest = newDraft(amount: 48_900, computed: 48_900)
        
        #expect(editor.isPrefill(prefill))
        #expect(editor.isPrefill(newDraft(amount: nil, computed: nil)))
        #expect(editor.refreshed(prefill, with: latest, isUntouched: true) == BalanceDraft(id: prefill.id, record: nil, isStart: false, amount: 48_900, currencyCode: "RUB", computed: 48_900, isApproximate: false))
    }
    
    @Test func prefillTypedOverAndRevertedTakesTheNewSum() {
        let prefill = newDraft(amount: 1_000, computed: 1_000)
        let latest = newDraft(amount: 900, computed: 900)
        let typed = editor.recomputed(prefill, with: latest)
        
        #expect(!editor.isPrefill(typed))
        #expect(editor.refreshed(typed, with: latest, isUntouched: true) == BalanceDraft(id: prefill.id, record: nil, isStart: false, amount: 900, currencyCode: "RUB", computed: 900, isApproximate: false))
    }
    
    @Test func onlyANewAdjustmentIsAPrefill() {
        let record = BalanceRecord(amount: 48_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        
        #expect(!editor.isPrefill(newDraft(isStart: true)))
        #expect(!editor.isPrefill(editDraft(of: record, computed: 48_000)))
        #expect(!editor.isPrefill(newDraft(amount: 47_500, computed: 48_200)))
    }
    
    @Test func recomputingLeavesTheStartAndEditsAlone() {
        let record = BalanceRecord(amount: 48_000, currencyCode: "RUB", now: Fixture.moment("2026-12-10", 9), calendar: Fixture.calendar)
        let start = newDraft(isStart: true)
        let edit = editDraft(of: record)
        let adjustment = newDraft(amount: 47_500, computed: 48_200)
        let latest = newDraft(amount: 48_900, computed: 48_900)
        
        #expect(editor.recomputed(start, with: latest) == start)
        #expect(editor.recomputed(edit, with: latest) == edit)
        #expect(editor.recomputed(adjustment, with: newDraft(isStart: true)) == adjustment)
    }
}
