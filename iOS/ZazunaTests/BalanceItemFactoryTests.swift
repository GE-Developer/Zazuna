//
//  BalanceItemFactoryTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

@MainActor
struct BalanceItemFactoryTests {
    private let factory = BalanceItemFactory(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-20")
    
    private var money: MoneyFormatter {
        Formatters.current.money
    }
    
    private func record(_ amount: Decimal, _ day: String, _ hour: Double = 9, code: String = "RUB") -> BalanceRecord {
        BalanceRecord(amount: amount, currencyCode: code, now: Fixture.day(day).addingTimeInterval(hour * 3_600), calendar: Fixture.calendar)
    }
    
    private func step(_ record: BalanceRecord, isStart: Bool = false, difference: Decimal? = nil, excluded: Int = 0) -> BalanceStep {
        BalanceStep(record: record, isStart: isStart, difference: difference, excludedCount: excluded)
    }
    
    private func dash(_ spoken: String) -> MoneyStrings {
        MoneyStrings(spoken: spoken, full: "—", rounded: "—", compact: "—")
    }
    
    private func texts(of strings: MoneyStrings) -> [String] {
        [strings.full, strings.rounded, strings.compact, strings.spokenText]
    }
    
    @Test func headerWithoutRecordsShowsADashReadAsNotEntered() {
        let header = factory.header(of: nil, baseCode: "RUB")
        
        #expect(header == BalanceHeaderItem(amount: dash(L10n("Balance.empty.spoken")), hasValue: false, footnote: nil))
        #expect(header.amount.spokenText == L10n("Balance.empty.spoken"))
    }
    
    @Test func headerWithoutARateShowsADashAndTheNote() {
        let header = factory.header(of: BalanceSummary(amount: nil, excludedCount: 2), baseCode: "RUB")
        
        #expect(header == BalanceHeaderItem(amount: dash(L10n("Assets.noRate")), hasValue: false, footnote: String(format: L10n("Payments.Cost.excluded"), 2)))
        #expect(header.footnote == CostSummary(excludedCount: 2).excludedText)
    }
    
    @Test func negativeBalanceUsesARealMinus() throws {
        let cents = try #require(Decimal(string: "-2500.5"))
        let header = factory.header(of: BalanceSummary(amount: -2_500, excludedCount: 0), baseCode: "RUB")
        let precise = factory.header(of: BalanceSummary(amount: cents, excludedCount: 0), baseCode: "RUB")
        
        #expect(header == BalanceHeaderItem(amount: money.minusStrings(money.trimmedStrings(-2_500, code: "RUB")), hasValue: true, footnote: nil))
        #expect(precise.amount == money.minusStrings(money.strings(cents, code: "RUB")))
        
        for text in texts(of: header.amount) + texts(of: precise.amount) {
            #expect(text.contains("\u{2212}"))
            #expect(!text.contains("-"))
        }
    }
    
    @Test func approximateBalanceGetsTheApproximateSign() {
        let plain = money.minusStrings(money.trimmedStrings(1_000, code: "RUB"))
        let header = factory.header(of: BalanceSummary(amount: 1_000, excludedCount: 2), baseCode: "RUB")
        let approximate = MoneyStrings(
            spoken: String(format: L10n("Amount.converted.spoken"), plain.spokenText),
            full: String(format: L10n("Assets.converted"), plain.full),
            rounded: String(format: L10n("Assets.converted"), plain.rounded),
            compact: String(format: L10n("Assets.converted"), plain.compact)
        )
        
        #expect(header == BalanceHeaderItem(amount: approximate, hasValue: true, footnote: CostSummary(excludedCount: 2).excludedText))
        #expect(money.approximateStrings(plain) == approximate)
        #expect(money.approximateStrings(plain, if: true) == approximate)
        #expect(money.approximateStrings(plain, if: false) == plain)
        #expect(factory.header(of: BalanceSummary(amount: 1_000, excludedCount: 0), baseCode: "RUB").amount == plain)
    }
    
    @Test func headerRoundsTheSumLikeTheAdjustPrefill() async throws {
        let residue = try #require(Decimal(string: "49900.001"))
        let tie = try #require(Decimal(string: "9012.345"))
        let usage = try Usage()
        let service = usage.balanceService(currency: try Usage.currency())
        try usage.balance.save(record(tie, "2026-11-10"))
        await service.refresh(today: today)
        let prefill = try #require(service.newDraft().amount)
        let summary = try await service.load(today: today).summary
        
        #expect(factory.header(of: BalanceSummary(amount: residue, excludedCount: 0), baseCode: "RUB") == factory.header(of: BalanceSummary(amount: 49_900, excludedCount: 0), baseCode: "RUB"))
        #expect(prefill == Decimal(string: "9012.35"))
        #expect(factory.header(of: summary, baseCode: "RUB") == factory.header(of: BalanceSummary(amount: prefill, excludedCount: 0), baseCode: "RUB"))
        #expect(factory.header(of: summary, baseCode: "RUB").amount == money.trimmedStrings(prefill, code: "RUB"))
    }
    
    @Test func firstRecordIsTheStartAndHasNoDifference() {
        let start = record(50_000, "2026-11-01")
        let adjustment = record(48_500, "2026-11-10")
        var coffee = Fixture.record(.spending, 1_000, on: "2026-11-05")
        coffee.createdAt = Fixture.day("2026-11-05").addingTimeInterval(12 * 3_600)
        let steps = BalanceCalculator(calendar: Fixture.calendar).steps(
            records: [adjustment, start],
            payments: [],
            spends: [coffee],
            incomes: [],
            baseCode: "RUB"
        ) { amount, code in code == "RUB" ? amount : nil }
        let rows = steps.map { factory.row(of: $0, baseCode: "RUB", today: today) }
        
        #expect(rows.map(\.isStart) == [true, false])
        #expect(rows.map(\.title) == [L10n("Balance.start"), L10n("Balance.adjustment")])
        #expect(rows.map(\.difference) == [nil, money.signedStrings(-500, code: "RUB").full])
        #expect(rows.first?.accessibilityLabel == [L10n("Balance.start"), rows[0].subtitle, rows[0].amount.spokenText].joined(separator: ", "))
        #expect(factory.row(of: step(start, isStart: true, difference: 700), baseCode: "RUB", today: today).difference == nil)
    }
    
    @Test func zeroDifferenceIsHidden() throws {
        let residue = try #require(Decimal(string: "-0.001"))
        let half = try #require(Decimal(string: "0.005"))
        let cent = try #require(Decimal(string: "0.01"))
        let adjustment = record(48_000, "2026-11-10")
        let zero = factory.row(of: step(adjustment, difference: 0), baseCode: "RUB", today: today)
        let unknown = factory.row(of: step(adjustment, difference: nil, excluded: 1), baseCode: "RUB", today: today)
        let rounded = factory.row(of: step(adjustment, difference: residue), baseCode: "RUB", today: today)
        let approximate = factory.row(of: step(adjustment, difference: residue, excluded: 1), baseCode: "RUB", today: today)
        let spoken = [L10n("Balance.adjustment"), zero.subtitle, zero.amount.spokenText].joined(separator: ", ")
        
        #expect(zero.difference == nil)
        #expect(unknown.difference == nil)
        #expect(rounded.difference == nil)
        #expect(approximate.difference == nil)
        #expect(zero.accessibilityLabel == spoken)
        #expect(unknown.accessibilityLabel == spoken)
        #expect(rounded.accessibilityLabel == spoken)
        #expect(approximate.accessibilityLabel == spoken)
        #expect(factory.row(of: step(adjustment, difference: half), baseCode: "RUB", today: today).difference == money.signedStrings(cent, code: "RUB").full)
        #expect(factory.differenceText(0, baseCode: "RUB", isApproximate: false) == String(format: L10n("Balance.difference"), money.signedStrings(0, code: "RUB").full))
    }
    
    @Test func rowsShowTheTypedSumInItsOwnCurrency() throws {
        let lari = try #require(Decimal(string: "-1250.5"))
        let dollars = record(100, "2026-11-10", 10.7, code: "USD")
        let debt = record(lari, "2026-11-12", 18, code: "GEL")
        let row = factory.row(of: step(dollars, difference: -500), baseCode: "RUB", today: today)
        let negative = factory.row(of: step(debt, difference: 250, excluded: 1), baseCode: "RUB", today: today)
        let spoken = [L10n("Balance.adjustment"), row.subtitle, row.amount.spokenText, factory.differenceText(-500, baseCode: "RUB", isApproximate: false)]
        
        #expect(row.record == dollars)
        #expect(row.id == dollars.id)
        #expect(row.amount == money.minusStrings(money.trimmedStrings(100, code: "USD")))
        #expect(row.subtitle == factory.dateText(of: dollars, today: today))
        #expect(row.difference == money.signedStrings(-500, code: "RUB").full)
        #expect(row.accessibilityLabel == spoken.joined(separator: ", "))
        #expect(negative.amount == money.minusStrings(money.strings(lari, code: "GEL")))
        #expect(!negative.amount.full.contains("-"))
        #expect(negative.difference == money.approximateStrings(money.signedStrings(250, code: "RUB")).full)
        #expect(negative.accessibilityLabel.hasSuffix(String(format: L10n("Balance.difference"), money.approximateStrings(money.signedStrings(250, code: "RUB")).spokenText)))
    }
    
    @Test func subtitleShowsTheYearOnlyForAnotherYear() {
        let thisYear = record(1_000, "2026-03-14", 10.7)
        let lastYear = record(1_000, "2025-12-14", 10.7)
        let style = Date.FormatStyle(locale: LanguageManager.shared.locale, calendar: Fixture.calendar).day().month(.abbreviated).hour().minute()
        
        #expect(factory.dateText(of: thisYear, today: today) == thisYear.createdAt.formatted(style))
        #expect(factory.dateText(of: thisYear, today: today) != thisYear.createdAt.formatted(style.year()))
        #expect(factory.dateText(of: lastYear, today: today) == lastYear.createdAt.formatted(style.year()))
        #expect(factory.dateText(of: thisYear, today: today) != factory.dateText(of: record(1_000, "2026-03-14", 15), today: today))
    }
    
    @Test func groupsAreMonthsNewestFirst() {
        let records = [
            record(10_000, "2025-12-20"),
            record(20_000, "2026-10-03"),
            record(30_000, "2026-10-28"),
            record(40_000, "2026-11-02", 9),
            record(45_000, "2026-11-02", 18)
        ]
        let steps = records.indices.map { index in
            step(records[index], isStart: index == 0, difference: index == 0 ? nil : Decimal(index))
        }
        let groups = factory.groups(of: steps, baseCode: "RUB", today: today)
        let dates = Formatters.current.dates
        
        #expect(groups.map(\.id) == ["month-2026-11-01", "month-2026-10-01", "month-2025-12-01"])
        #expect(groups.map(\.title) == [
            dates.monthTitle(Fixture.day("2026-11-01"), today: today),
            dates.monthTitle(Fixture.day("2026-10-01"), today: today),
            dates.monthTitle(Fixture.day("2025-12-01"), today: today)
        ])
        #expect(groups.map { $0.items.map(\.id) } == [[records[4].id, records[3].id], [records[2].id, records[1].id], [records[0].id]])
        #expect(groups.flatMap(\.items).map(\.isStart) == [false, false, false, false, true])
        #expect(factory.groups(of: [], baseCode: "RUB", today: today).isEmpty)
    }
    
    @Test func textsNeverUseDotSeparators() throws {
        let cents = try #require(Decimal(string: "0.5"))
        let steps = [
            step(record(50_000, "2026-10-01"), isStart: true),
            step(record(48_000, "2026-10-15", 12, code: "USD"), difference: -1_250, excluded: 2),
            step(record(-300, "2026-11-01"), difference: cents),
            step(record(0, "2026-11-10"), difference: 0)
        ]
        let headers = [
            factory.header(of: nil, baseCode: "RUB"),
            factory.header(of: BalanceSummary(amount: nil, excludedCount: 1), baseCode: "RUB"),
            factory.header(of: BalanceSummary(amount: -2_500, excludedCount: 3), baseCode: "RUB")
        ]
        let groups = factory.groups(of: steps, baseCode: "RUB", today: today)
        var found = headers.flatMap { texts(of: $0.amount) + [$0.footnote].compactMap { $0 } }
        
        for group in groups {
            found.append(group.title)
            
            for item in group.items {
                found += [item.title, item.subtitle, item.accessibilityLabel] + texts(of: item.amount) + [item.difference].compactMap { $0 }
            }
        }
        
        found.append(factory.differenceText(-1_250, baseCode: "RUB", isApproximate: true))
        
        #expect(found.count > 20)
        
        for text in found {
            #expect(!text.contains(" \u{00B7} "))
            #expect(!text.contains("\u{2022}"))
        }
    }
    
    @Test func minusStringsReplaceTheHyphenEverywhere() {
        let formatter = MoneyFormatter(locale: Locale(identifier: "en_US"))
        let hyphenated = MoneyStrings(spoken: "-5 dollars", full: "-$5.25", rounded: "-$5", compact: "-$5")
        let unspoken = MoneyStrings(full: "-$5", rounded: "-$5", compact: "-$5")
        let negative = formatter.minusStrings(formatter.trimmedStrings(-2_500, code: "USD"))
        let positive = formatter.trimmedStrings(2_500, code: "USD")
        
        #expect(formatter.minusStrings(hyphenated) == MoneyStrings(spoken: "\u{2212}5 dollars", full: "\u{2212}$5.25", rounded: "\u{2212}$5", compact: "\u{2212}$5"))
        #expect(formatter.minusStrings(unspoken).spoken == nil)
        #expect(formatter.minusStrings(unspoken).spokenText == "\u{2212}$5")
        #expect(negative.full == "\u{2212}" + positive.full)
        #expect(negative.rounded == "\u{2212}" + positive.rounded)
        #expect(formatter.minusStrings(positive) == positive)
    }
    
    @Test func roundingKeepsTheGivenFractionDigits() throws {
        let value = try #require(Decimal(string: "49900.005"))
        let negative = try #require(Decimal(string: "-12.346"))
        let half = try #require(Decimal(string: "2.5"))
        
        #expect(value.rounded(fractionDigits: 2) == Decimal(string: "49900.01"))
        #expect(value.rounded(fractionDigits: 0) == Decimal(49_900))
        #expect(negative.rounded(fractionDigits: 2) == Decimal(string: "-12.35"))
        #expect(half.rounded == Decimal(3))
        #expect(half.rounded == half.rounded(fractionDigits: 0))
        #expect(Decimal(7).isWhole)
    }
}
