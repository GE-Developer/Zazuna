//
//  LedgerCalculatorTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct LedgerTotalsTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    
    @Test func summaryAddsIncomeAndExpensesSeparately() {
        let entries = [
            Fixture.entry(.income, 60_000, category: .rent),
            Fixture.entry(.expense, 2_500, category: .cleaning),
            Fixture.entry(.expense, 1_240, category: .supplies)
        ]
        let summary = calculator.summary(of: entries, code: "RUB", exchange: Fixture.exchange)
        
        #expect(summary.income == 60_000)
        #expect(summary.expense == 3_740)
        #expect(summary.net == 56_260)
        #expect(summary.excludedCount == 0)
    }
    
    @Test func lossGivesNegativeNet() {
        let summary = calculator.summary(of: [Fixture.entry(.expense, 500), Fixture.entry(.income, 200)], code: "RUB", exchange: Fixture.exchange)
        
        #expect(summary.net == -300)
    }
    
    @Test func periodsSplitByMonthYearAndAllTime() {
        let entries = ["2025-12-31", "2026-10-31", "2026-11-01", "2026-11-30", "2026-12-01"].map { Fixture.entry(.expense, 1, on: $0) }
        let days = { (period: LedgerPeriod) in calculator.entries(entries, in: period).map(\.day) }
        
        #expect(days(.month(Fixture.day("2026-11-15"))) == Fixture.days("2026-11-01", "2026-11-30"))
        #expect(days(.year(Fixture.day("2026-06-01"))) == Fixture.days("2026-10-31", "2026-11-01", "2026-11-30", "2026-12-01"))
        #expect(days(.all).count == 5)
    }
    
    @Test func monthsAndYearsAreUniqueNewestFirstAndIncludeTheCurrentOne() {
        let entries = ["2026-09-03", "2026-09-20", "2025-07-01"].map { Fixture.entry(.income, 1, on: $0) }
        let today = Fixture.day("2026-11-27")
        
        #expect(calculator.months(of: entries, today: today, keeping: .all) == Fixture.days("2026-11-01", "2026-09-01", "2025-07-01"))
        #expect(calculator.years(of: entries, today: today, keeping: .all) == Fixture.days("2026-01-01", "2025-01-01"))
    }
    
    @Test func selectedPeriodStaysInTheListWithoutEntries() {
        let today = Fixture.day("2026-11-27")
        let august = LedgerPeriod.month(Fixture.day("2026-08-01"))
        let oldYear = LedgerPeriod.year(Fixture.day("2024-01-01"))
        
        #expect(calculator.months(of: [], today: today, keeping: august) == Fixture.days("2026-11-01", "2026-08-01"))
        #expect(calculator.years(of: [], today: today, keeping: oldYear) == Fixture.days("2026-01-01", "2024-01-01"))
        #expect(calculator.months(of: [], today: today, keeping: oldYear) == Fixture.days("2026-11-01"))
        #expect(calculator.years(of: [], today: today, keeping: august) == Fixture.days("2026-01-01"))
    }
    
    @Test func expensesAreGroupedByCategoryWithoutIncome() {
        let entries = [
            Fixture.entry(.expense, 2_000, category: .cleaning),
            Fixture.entry(.expense, 500, category: .cleaning),
            Fixture.entry(.expense, 700, category: .utilities),
            Fixture.entry(.income, 50_000, category: .rent)
        ]
        let expenses = Dictionary(uniqueKeysWithValues: calculator.expenses(of: entries, code: "RUB", exchange: Fixture.exchange).map { ($0.category, $0.amount) })
        
        #expect(expenses == [.cleaning: 2_500, .utilities: 700])
    }
}

struct LedgerCurrencyTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    
    @Test func entryInTheAssetCurrencyIsTakenAsIs() {
        #expect(calculator.amount(of: Fixture.entry(.expense, 100), in: "RUB", exchange: Fixture.noExchange) == 100)
    }
    
    @Test func savedSnapshotBeatsTheLiveRate() {
        var entry = Fixture.entry(.income, 100, code: "USD")
        entry.assetAmount = 9_500
        entry.assetCode = "RUB"
        
        #expect(calculator.amount(of: entry, in: "RUB", exchange: Fixture.exchange) == 9_500)
    }
    
    @Test func liveRateIsUsedAfterTheAssetCurrencyChanged() {
        var entry = Fixture.entry(.income, 100, code: "USD")
        entry.assetAmount = 9_500
        entry.assetCode = "RUB"
        
        #expect(calculator.amount(of: entry, in: "EUR", exchange: Fixture.exchange) == 90)
    }
    
    @Test func entryWithoutRateIsLeftOutAndCounted() {
        let entries = [Fixture.entry(.income, 1_000), Fixture.entry(.expense, 10, code: "USD")]
        let summary = calculator.summary(of: entries, code: "RUB", exchange: Fixture.noExchange)
        
        #expect(summary.income == 1_000)
        #expect(summary.expense == 0)
        #expect(summary.excludedCount == 1)
    }
    
    @Test func snapshotStoresTheAmountInTheAssetCurrency() {
        let foreign = calculator.snapshot(of: Fixture.entry(.expense, 10, code: "USD"), assetCode: "RUB", exchange: Fixture.exchange)
        let local = calculator.snapshot(of: Fixture.entry(.expense, 10), assetCode: "RUB", exchange: Fixture.noExchange)
        let missing = calculator.snapshot(of: Fixture.entry(.expense, 10, code: "USD"), assetCode: "RUB", exchange: Fixture.noExchange)
        
        #expect(foreign.assetAmount == 900)
        #expect(foreign.assetCode == "RUB")
        #expect(local.assetAmount == 10)
        #expect(missing.assetAmount == nil)
    }
}

struct LedgerTrendTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private func trend(_ entries: [AssetEntry], value: Decimal = 12_500_000) -> LedgerTrend? {
        calculator.trend(of: entries, value: value, code: "RUB", today: today, exchange: Fixture.exchange)
    }
    
    @Test func yieldIsTheNetOfTheLastTwelveMonthsToTheValue() {
        let entries = [
            Fixture.entry(.income, 450_000, on: "2026-03-01"),
            Fixture.entry(.expense, 37_400, on: "2026-11-27"),
            Fixture.entry(.income, 999_999, on: "2025-10-01")
        ]
        
        #expect(trend(entries) == .yield(net: 412_600, ratio: NSDecimalNumber(decimal: Decimal(412_600) / 12_500_000).doubleValue, excludedCount: 0))
    }
    
    @Test func windowStartsTheDayAfterTheSameDayLastYear() {
        let outside = trend([Fixture.entry(.income, 100, on: "2025-11-27")])
        let inside = trend([Fixture.entry(.income, 100, on: "2025-11-28")])
        
        #expect(outside == nil)
        #expect(inside == .yield(net: 100, ratio: NSDecimalNumber(decimal: Decimal(100) / 12_500_000).doubleValue, excludedCount: 0))
    }
    
    @Test func withoutIncomeItShowsTheMonthlyCostSinceTheFirstEntry() {
        let entries = [
            Fixture.entry(.expense, 12_000, on: "2026-09-15"),
            Fixture.entry(.expense, 9_000, on: "2026-10-02"),
            Fixture.entry(.expense, 9_000, on: "2026-11-20")
        ]
        
        #expect(trend(entries) == .ownership(monthly: 10_000, excludedCount: 0))
    }
    
    @Test func monthlyCostCountsAtLeastOneAndAtMostTwelveMonths() {
        #expect(trend([Fixture.entry(.expense, 4_000, on: "2026-11-27")]) == .ownership(monthly: 4_000, excludedCount: 0))
        #expect(trend([Fixture.entry(.expense, 12_000, on: "2025-11-28")]) == .ownership(monthly: 1_000, excludedCount: 0))
    }
    
    @Test func incomeWithoutRateKeepsTheYieldAndIsCounted() {
        let entries = [
            Fixture.entry(.income, 100, on: "2026-11-01", code: "ZZZ"),
            Fixture.entry(.expense, 5_000, on: "2026-11-02")
        ]
        let ratio = NSDecimalNumber(decimal: Decimal(-5_000) / 12_500_000).doubleValue
        
        #expect(trend(entries) == .yield(net: -5_000, ratio: ratio, excludedCount: 1))
        #expect(trend(entries)?.excludedCount == 1)
    }
    
    @Test func expenseWithoutRateIsCountedInTheMonthlyCost() {
        let entries = [
            Fixture.entry(.expense, 3_000, on: "2026-11-27"),
            Fixture.entry(.expense, 10, on: "2026-11-27", code: "ZZZ")
        ]
        
        #expect(trend(entries) == .ownership(monthly: 3_000, excludedCount: 1))
    }
    
    @Test func trendIsHiddenWithoutValueOrRecentEntries() {
        #expect(trend([Fixture.entry(.income, 100, on: "2026-11-01")], value: 0) == nil)
        #expect(trend([Fixture.entry(.income, 100, on: "2024-01-01")]) == nil)
        #expect(trend([]) == nil)
    }
}

struct LedgerEntryDefaultsTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    private let flat = Asset(name: "Квартира", amount: 12_500_000, currencyCode: "RUB", category: .realEstate)
    private let today = Fixture.day("2026-11-27")
    
    @Test func preferredKindFollowsTheAssetTypeAndThenTheLastEntry() {
        #expect(calculator.preferredKind(of: [], category: .deposits) == .income)
        #expect(calculator.preferredKind(of: [], category: .crypto) == .income)
        #expect(calculator.preferredKind(of: [], category: .vehicles) == .expense)
        #expect(calculator.preferredKind(of: [Fixture.entry(.expense, 10, category: .fees)], category: .deposits) == .expense)
    }
    
    @Test func plainDraftUsesTheLastCurrencyAndCategoryWithAnEmptyAmount() {
        let entries = [
            Fixture.entry(.expense, 900, category: .utilities, minutesAgo: 60),
            Fixture.entry(.expense, 20, category: .cleaning, code: "USD", minutesAgo: 1)
        ]
        let draft = calculator.draft(for: flat, kind: .expense, entries: entries, today: today)
        
        #expect(draft.amount == 0)
        #expect(draft.currencyCode == "USD")
        #expect(draft.category == .cleaning)
    }
    
    @Test func firstDraftUsesTheAssetCurrencyAndTheFirstCategory() {
        let expense = calculator.draft(for: flat, kind: .expense, entries: [], today: today)
        let income = calculator.draft(for: flat, kind: .income, entries: [], today: today)
        
        #expect(expense.currencyCode == "RUB")
        #expect(expense.category == .cleaning)
        #expect(income.category == .rent)
    }
    
    @Test func formKeepsAForeignCategoryBeforeOther() {
        #expect(calculator.categories(for: .vehicles, kind: .expense, keeping: .fuel) == AssetEntryCategory.choices(for: .vehicles, kind: .expense))
        #expect(calculator.categories(for: .deposits, kind: .expense, keeping: .cleaning) == [.fees, .taxes, .cleaning, .other])
    }
    
    @Test func addMenuStartsWithThePreferredKind() {
        #expect(calculator.kindOrder(of: [], category: .deposits) == [.income, .expense])
        #expect(calculator.kindOrder(of: [], category: .vehicles) == [.expense, .income])
        #expect(calculator.kindOrder(of: [Fixture.entry(.income, 1, category: .rides)], category: .vehicles) == [.income, .expense])
    }
    
    @Test func prefillFillsOnlyAnEmptyAmount() {
        let entries = [Fixture.entry(.expense, 2_500, category: .cleaning)]
        let choice = LedgerChoice(kind: .expense, category: .cleaning)
        
        #expect(calculator.prefill(for: choice, in: entries, isAmountEmpty: false, currencyCode: "RUB", isCurrencyChosen: false) == nil)
        #expect(calculator.prefill(for: choice, in: entries, isAmountEmpty: true, currencyCode: "RUB", isCurrencyChosen: false)?.amount == 2_500)
        #expect(calculator.prefill(for: LedgerChoice(kind: .income, category: .cleaning), in: entries, isAmountEmpty: true, currencyCode: "RUB", isCurrencyChosen: false) == nil)
    }
    
    @Test func prefillKeepsTheCurrencyTheUserChose() {
        let entries = [
            Fixture.entry(.expense, 2_500, category: .cleaning, minutesAgo: 60),
            Fixture.entry(.expense, 30, category: .cleaning, code: "USD", minutesAgo: 1)
        ]
        let choice = LedgerChoice(kind: .expense, category: .cleaning)
        let free = calculator.prefill(for: choice, in: entries, isAmountEmpty: true, currencyCode: "EUR", isCurrencyChosen: false)
        let chosen = calculator.prefill(for: choice, in: entries, isAmountEmpty: true, currencyCode: "RUB", isCurrencyChosen: true)
        let unknown = calculator.prefill(for: choice, in: entries, isAmountEmpty: true, currencyCode: "EUR", isCurrencyChosen: true)
        
        #expect(free?.amount == 30)
        #expect(free?.currencyCode == "USD")
        #expect(chosen?.amount == 2_500)
        #expect(chosen?.currencyCode == "RUB")
        #expect(unknown == nil)
    }
    
    @Test func repeatedEntryIsANewEntryForToday() {
        let original = Fixture.entry(.income, 52_000, on: "2026-10-01", category: .rent)
        let now = Fixture.day("2026-11-27").addingTimeInterval(3_600)
        let copy = calculator.repeated(original, now: now)
        
        #expect(copy.id != original.id)
        #expect(copy.day == Fixture.day("2026-11-27"))
        #expect(copy.createdAt == now)
        #expect(copy.amount == 52_000)
        #expect(copy.choice == original.choice)
    }
}

struct LedgerCategoryTests {
    @Test func everySetEndsWithOtherAndHasAtMostEightItems() {
        for asset in AssetCategory.allCases {
            for kind in AssetEntryKind.allCases {
                let choices = AssetEntryCategory.choices(for: asset, kind: kind)
                
                #expect(choices.last == .other, "\(asset) \(kind)")
                #expect(choices.filter { $0 == .other }.count == 1, "\(asset) \(kind)")
                #expect(choices.count <= 8, "\(asset) \(kind)")
                #expect(choices.count >= 2, "\(asset) \(kind)")
                #expect(Set(choices).count == choices.count, "\(asset) \(kind)")
            }
        }
    }
    
    @Test func expenseColorsDifferWithinAnAssetAndAvoidGreenAndRedSlots() {
        let reserved: Set<Int> = [2, 5, 7]
        
        for asset in AssetCategory.allCases {
            let colors = AssetEntryCategory.choices(for: asset, kind: .expense).compactMap(\.colorIndex)
            
            #expect(Set(colors).count == colors.count, "\(asset)")
            #expect(reserved.isDisjoint(with: colors), "\(asset)")
            #expect(colors.allSatisfy { (0..<ShareColor.paletteSize).contains($0) }, "\(asset)")
        }
        
        #expect(AssetEntryCategory.other.colorIndex == nil)
        #expect(AssetEntryCategory.other.shareID == nil)
    }

}

struct LedgerShareTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    
    private func group(_ entries: [AssetEntry]) -> ShareGroup {
        calculator.shareGroup(of: entries, code: "RUB", otherTitle: "Прочее", title: \.rawValue, exchange: Fixture.exchange)
    }
    
    @Test func topElevenCategoriesStayAndTheRestGoToOther() {
        let categories: [AssetEntryCategory] = [
            .cleaning, .utilities, .repairs, .supplies, .taxes, .insurance, .mortgage,
            .fuel, .service, .wash, .parking, .fines, .purchases
        ]
        let entries = categories.enumerated().map { Fixture.entry(.expense, Decimal(1_300 - $0.offset * 100), category: $0.element) }
        let group = group(entries)
        
        #expect(group.shares.map(\.id) == categories.prefix(11).map(\.rawValue) + [CostShare.otherID])
        #expect(group.shares.last?.amount == 300)
        #expect(group.shares.last?.title == "Прочее")
        #expect(group.summary.amount == 9_100)
    }
    
    @Test func otherCategoryJoinsTheOtherShare() {
        let group = group([
            Fixture.entry(.expense, 100, category: .cleaning),
            Fixture.entry(.expense, 500, category: .other),
            Fixture.entry(.expense, 70, category: .utilities)
        ])
        
        #expect(group.shares.map(\.id) == ["cleaning", "utilities", CostShare.otherID])
        #expect(group.shares.last?.amount == 500)
        #expect(group.shares.last?.color == .category(index: nil))
    }
    
    @Test func onlyExpensesMakeTheSharesAndMissingRatesAreCounted() {
        let group = group([
            Fixture.entry(.income, 50_000, category: .rent),
            Fixture.entry(.income, 5, category: .rent, code: "ZZZ"),
            Fixture.entry(.expense, 100, category: .cleaning),
            Fixture.entry(.expense, 50, category: .utilities),
            Fixture.entry(.expense, 10, category: .repairs, code: "ZZZ")
        ])
        
        #expect(group.shares.map(\.id) == ["cleaning", "utilities"])
        #expect(group.summary.amount == 150)
        #expect(group.summary.excludedCount == 1)
    }
}

@MainActor
struct LedgerItemFactoryTests {
    private let factory = LedgerItemFactory()
    private let flat = Asset(name: "Квартира", amount: 1_000_000, currencyCode: "RUB", category: .realEstate)
    private let today = Fixture.day("2026-11-27")
    private let money = MoneyFormatter(locale: LanguageManager.shared.locale)
    
    @Test func monthJournalIsGroupedByDayNewestFirstWithNetTotals() {
        let entries = [
            Fixture.entry(.expense, 2_500, on: "2026-11-27", assetID: flat.id),
            Fixture.entry(.income, 60_000, on: "2026-11-26", assetID: flat.id),
            Fixture.entry(.expense, 1_240, on: "2026-11-26", assetID: flat.id)
        ]
        let groups = factory.groups(of: entries, asset: flat, byMonth: false, today: today)
        
        #expect(groups.map(\.id) == ["day-2026-11-27", "day-2026-11-26"])
        #expect(groups.map(\.items.count) == [1, 2])
        #expect(groups.map(\.total) == [money.signedStrings(-2_500, code: "RUB"), money.signedStrings(58_760, code: "RUB")])
    }
    
    @Test func longerPeriodsAreGroupedByMonth() {
        let entries = ["2026-11-20", "2026-11-02", "2026-10-05", "2025-12-31"].map { Fixture.entry(.expense, 1, on: $0, assetID: flat.id) }
        let groups = factory.groups(of: entries, asset: flat, byMonth: true, today: today)
        
        #expect(groups.map(\.id) == ["month-2026-11-01", "month-2026-10-01", "month-2025-12-01"])
        #expect(groups.map(\.items.count) == [2, 1, 1])
    }
    
    @Test func rowLineShowsOnlyTheCurrentMonth() throws {
        let entries = [
            Fixture.entry(.income, 50_000, on: "2026-11-03", assetID: flat.id),
            Fixture.entry(.expense, 8_000, on: "2026-10-30", assetID: flat.id)
        ]
        let line = try #require(factory.line(for: flat, entries: entries, today: today))
        
        #expect(line.amount == money.signedStrings(50_000, code: "RUB"))
        #expect(line.isIncome)
        #expect(factory.line(for: flat, entries: [entries[1]], today: today) == nil)
    }
    
    @Test func rowLineMarksATotalWithMissingRatesAsApproximate() throws {
        let entries = [
            Fixture.entry(.expense, 8_000, on: "2026-11-10", assetID: flat.id),
            Fixture.entry(.income, 100, on: "2026-11-10", code: "ZZZ", assetID: flat.id)
        ]
        let line = try #require(factory.line(for: flat, entries: entries, today: today))
        let exact = money.signedStrings(-8_000, code: "RUB")
        
        #expect(line.amount.full == String(format: L10n("Assets.converted"), exact.full))
        #expect(!line.isIncome)
        #expect(factory.groups(of: entries, asset: flat, byMonth: false, today: today).first?.total != exact)
    }
}

struct SignedMoneyTests {
    private let russian = MoneyFormatter(locale: Locale(identifier: "ru_RU"))
    
    @Test func signsUseTrueMinusAndPlusAndZeroHasNone() {
        let loss = russian.signedStrings(-18_650, code: "RUB")
        let profit = russian.signedStrings(41_350, code: "RUB")
        let zero = russian.signedStrings(0, code: "RUB")
        
        #expect(loss.full.hasPrefix("\u{2212}18"))
        #expect(!loss.full.contains("-"))
        #expect(profit.full.hasPrefix("+41"))
        #expect(zero.full.first == "0")
    }
    
    @Test func wholeAmountsHaveNoFraction() {
        #expect(!russian.signedStrings(2_500, code: "RUB").full.contains(","))
        #expect(russian.signedStrings(Decimal(string: "12.5")!, code: "RUB").full.contains(","))
    }
    
    @Test func ratioUsesTrueMinusAndOneDecimal() {
        let percent = PercentFormatter(locale: Locale(identifier: "ru_RU"))
        
        #expect(percent.ratioString(0.033).hasPrefix("3,3"))
        #expect(percent.ratioString(-0.004).hasPrefix("\u{2212}0,4"))
    }
}

struct LedgerQAAssetsTests {
    private let calculator = AssetLedgerCalculator(calendar: Fixture.calendar)
    private let today = Fixture.day("2026-11-27")
    
    private func snapshotted(_ entry: AssetEntry, assetCode: String) -> AssetEntry {
        calculator.snapshot(of: entry, assetCode: assetCode, exchange: Fixture.exchange)
    }
    
    @Test func draftAfterTheAssetCurrencyChangedUsesTheNewAssetCurrency() {
        var flat = Asset(name: "Квартира", amount: 150_000, currencyCode: "USD", category: .realEstate)
        let entries = [
            snapshotted(Fixture.entry(.expense, 40, category: .utilities, code: "USD", minutesAgo: 60), assetCode: "USD"),
            snapshotted(Fixture.entry(.income, 900, category: .rent, code: "USD", minutesAgo: 30), assetCode: "USD")
        ]
        flat.currencyCode = "RUB"
        
        let draft = calculator.draft(for: flat, kind: .expense, entries: entries, today: today)
        
        #expect(draft.currencyCode == "RUB")
    }
    
    @Test func draftKeepsAForeignCurrencyChosenAfterTheAssetCurrency() {
        let flat = Asset(name: "Квартира", amount: 12_500_000, currencyCode: "RUB", category: .realEstate)
        let entries = [snapshotted(Fixture.entry(.expense, 20, category: .cleaning, code: "USD"), assetCode: "RUB")]
        
        let draft = calculator.draft(for: flat, kind: .expense, entries: entries, today: today)
        
        #expect(draft.currencyCode == "USD")
    }
    
    @Test func snapshotWithoutRateKeepsTheEntryButLeavesItOutUntilARateAppears() {
        let entry = calculator.snapshot(of: Fixture.entry(.expense, 10, code: "GEL"), assetCode: "RUB", exchange: Fixture.noExchange)
        
        #expect(entry.assetAmount == nil)
        #expect(entry.assetCode == "RUB")
        #expect(calculator.summary(of: [entry], code: "RUB", exchange: Fixture.noExchange) == LedgerSummary(excludedCount: 1))
        
        let rated = { (amount: Decimal, source: String, target: String) -> Decimal? in
            source == "GEL" && target == "RUB" ? amount * 30 : nil
        }
        #expect(calculator.summary(of: [entry], code: "RUB", exchange: rated).expense == 300)
    }
    
    @Test func snapshotOfAnotherAssetCurrencyIsNotUsed() {
        let entry = snapshotted(Fixture.entry(.income, 90, code: "RUB"), assetCode: "USD")
        
        #expect(entry.assetAmount == 1)
        #expect(calculator.amount(of: entry, in: "EUR", exchange: Fixture.exchange) == Decimal(string: "0.9"))
        #expect(calculator.amount(of: entry, in: "USD", exchange: Fixture.noExchange) == 1)
    }
    
    @Test func trendIgnoresAnEntryOfTomorrowAndCountsTodayInTheWindow() {
        let entries = [
            Fixture.entry(.expense, 3_000, on: "2026-11-27"),
            Fixture.entry(.expense, 9_000, on: "2026-11-28")
        ]
        
        #expect(calculator.trend(of: entries, value: 1_000_000, code: "RUB", today: today, exchange: Fixture.exchange) == .ownership(monthly: 3_000, excludedCount: 0))
    }
    
    @Test func yearAndAllTimeAgreeForEntriesOfOneYear() {
        let entries = ["2026-01-01", "2026-06-15", "2026-12-31"].map { Fixture.entry(.income, 100, on: $0) }
        let year = calculator.entries(entries, in: .year(Fixture.day("2026-03-03")))
        
        #expect(year.count == 3)
        #expect(calculator.entries(entries, in: .all).count == 3)
        #expect(calculator.entries(entries, in: .year(Fixture.day("2025-12-31"))).isEmpty)
    }
}
