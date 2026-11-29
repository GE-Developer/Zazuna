//
//  MoneyTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct AmountParserTests {
    private let russian = AmountParser(locale: Locale(identifier: "ru_RU"))
    private let english = AmountParser(locale: Locale(identifier: "en_US"))
    
    @Test(arguments: [
        ("1234,56", Decimal(string: "1234.56")),
        ("12.5", Decimal(string: "12.5")),
        (" 1 000 ", Decimal(1000)),
        ("0,99", Decimal(string: "0.99")),
        ("", nil),
        (",", nil),
        ("12a", nil),
        ("1.2.3", nil),
        ("-5", nil),
        ("12345678901234567", nil)
    ])
    func russianAmount(text: String, expected: Decimal?) {
        #expect(russian.amount(from: text) == expected)
    }
    
    @Test(arguments: [
        ("1,234.567", 2, "1234.56"),
        ("12.5", 2, "12.5"),
        ("12.", 2, "12."),
        ("12.5", 0, "12"),
        ("1234567890123456", 2, "123456789012")
    ])
    func englishSanitizing(text: String, digits: Int, expected: String) {
        #expect(english.sanitized(text, fractionDigits: digits) == expected)
    }
    
    @Test func russianInputTreatsDotWithThreeDigitsAsThousands() {
        #expect(russian.sanitized("1.234", fractionDigits: 2) == "1234")
        #expect(russian.sanitized("12.5", fractionDigits: 2) == "12,5")
        #expect(russian.sanitized("1 234,567", fractionDigits: 2) == "1234,56")
    }
    
    @Test func amountIsShownWithTheLocaleSeparator() {
        #expect(russian.text(from: Decimal(string: "12.5")) == "12,5")
        #expect(english.text(from: Decimal(string: "12.5")) == "12.5")
        #expect(russian.text(from: nil) == "")
    }
}

struct CurrencyTests {
    private let rates = ExchangeRates(
        rates: ["USD": 1, "RUB": 90, "EUR": Decimal(string: "0.9")!, "BAD": 0],
        updatedAt: .now,
        nextUpdateAt: .now
    )
    
    @Test(arguments: [("USD", 2), ("RUB", 2), ("JPY", 0), ("KWD", 3)])
    func fractionDigits(code: String, digits: Int) {
        #expect(CurrencyDigits.fractionDigits(of: code) == digits)
    }
    
    @Test func convertsThroughTheBaseRate() {
        #expect(rates.convert(90, from: "RUB", to: "USD") == 1)
        #expect(rates.convert(9, from: "EUR", to: "RUB") == 900)
    }
    
    @Test func sameCurrencyNeedsNoRate() {
        #expect(rates.convert(42, from: "GEL", to: "GEL") == 42)
    }
    
    @Test func missingOrZeroRateGivesNoAmount() {
        #expect(rates.convert(10, from: "GEL", to: "USD") == nil)
        #expect(rates.convert(10, from: "USD", to: "GEL") == nil)
        #expect(rates.convert(10, from: "BAD", to: "USD") == nil)
    }
}

struct MoneyFormatterTests {
    private let formatter = MoneyFormatter(locale: Locale(identifier: "en_US"))
    
    @Test func fullAndRoundedStrings() {
        let strings = formatter.strings(Decimal(string: "1234.4")!, code: "USD")
        
        #expect(strings.full == "$1,234.40")
        #expect(strings.rounded == "$1,234")
    }
    
    @Test func trimmedStringsDropZeroCents() {
        #expect(formatter.trimmedStrings(1200, code: "USD").full == "$1,200")
        #expect(formatter.trimmedStrings(Decimal(string: "12.5")!, code: "USD").full == "$12.50")
    }
}

struct QAMoneyTests {
    private let russian = MoneyFormatter(locale: Locale(identifier: "ru_RU"))
    private let english = MoneyFormatter(locale: Locale(identifier: "en_US"))
    private let russianParser = AmountParser(locale: Locale(identifier: "ru_RU"))
    private let englishParser = AmountParser(locale: Locale(identifier: "en_US"))
    
    private func plain(_ text: String) -> String {
        String(text.map { $0.isWhitespace ? " " : $0 })
    }
    
    @Test func russianMoneyUsesSpacesCommaAndTrailingSymbol() {
        let strings = russian.strings(Decimal(string: "1234.5")!, code: "RUB")
        
        #expect(plain(strings.full) == "1 234,50 ₽")
        #expect(plain(strings.rounded) == "1 234 ₽")
        #expect(plain(russian.string(Decimal(string: "999999999999.99")!, code: "RUB")) == "999 999 999 999,99 ₽")
    }
    
    @Test func currenciesKeepTheirOwnFractionDigits() {
        #expect(english.string(1500, code: "JPY") == "¥1,500")
        #expect(plain(english.string(Decimal(string: "1.5")!, code: "KWD")) == "KWD 1.500")
        #expect(english.trimmedStrings(1500, code: "JPY").full == "¥1,500")
    }
    
    @Test func signedStringsUseARealMinus() {
        let strings = russian.signedStrings(Decimal(string: "-1234.5")!, code: "RUB")
        
        #expect(plain(strings.full) == "\u{2212}1 234,50 ₽")
        #expect(!strings.rounded.contains("-"))
    }
    
    @Test func pastedAmountsWithGroupingAreReadAsWholeNumbers() {
        #expect(russianParser.amount(from: russianParser.sanitized("1 000,50", fractionDigits: 2)) == Decimal(string: "1000.5"))
        #expect(russianParser.amount(from: russianParser.sanitized("1\u{00A0}000,50", fractionDigits: 2)) == Decimal(string: "1000.5"))
        #expect(englishParser.amount(from: englishParser.sanitized("1,000,000", fractionDigits: 2)) == 1_000_000)
        #expect(englishParser.amount(from: englishParser.sanitized("1,000.5", fractionDigits: 2)) == Decimal(string: "1000.5"))
        #expect(russianParser.amount(from: russianParser.sanitized("1.000,5", fractionDigits: 2)) == Decimal(string: "1000.5"))
    }
    
    @Test func fractionIsCutToTheCurrencyDigitsAndTheWholePartToTwelveDigits() {
        #expect(russianParser.sanitized("0,005", fractionDigits: 2) == "0,00")
        #expect(russianParser.sanitized("1500,5", fractionDigits: 0) == "1500")
        #expect(russianParser.sanitized("1,2345", fractionDigits: 3) == "1,234")
        #expect(russianParser.amount(from: "999999999999,99") == Decimal(string: "999999999999.99"))
    }
}

@MainActor
struct CurrencyManagerQATests {
    private func manager(defaults: UserDefaults = UserDefaults(suiteName: UUID().uuidString)!, cacheURL: URL? = nil) -> CurrencyManager {
        CurrencyManager(
            defaults: defaults,
            cacheURL: cacheURL ?? FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        )
    }
    
    @Test func freshInstallStartsWithTheCurrencyOfTheRegion() {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let fresh = { (identifier: String) in
            CurrencyManager(defaults: UserDefaults(suiteName: UUID().uuidString)!, cacheURL: url, locale: Locale(identifier: identifier)).baseCode
        }
        
        #expect(fresh("ru_RU") == "RUB")
        #expect(fresh("ka_GE") == "GEL")
        #expect(fresh("en_US") == "USD")
        #expect(fresh("en") == "USD")
    }
    
    @Test func savedBaseCurrencyWinsOverTheRegionAndTheFirstChoiceIsKept() {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let first = CurrencyManager(defaults: defaults, cacheURL: url, locale: Locale(identifier: "ru_RU"))
        let moved = CurrencyManager(defaults: defaults, cacheURL: url, locale: Locale(identifier: "de_DE"))
        
        #expect(first.baseCode == "RUB")
        #expect(moved.baseCode == "RUB")
        
        moved.baseCode = "GEL"
        
        #expect(CurrencyManager(defaults: defaults, cacheURL: url, locale: Locale(identifier: "en_US")).baseCode == "GEL")
    }
    
    @Test func baseCurrencyAndCachedRatesSurviveARestart() throws {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString).appending(path: "Rates.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(Fixture.rates).write(to: url)
        
        let first = manager(defaults: defaults, cacheURL: url)
        first.baseCode = "RUB"
        let second = manager(defaults: defaults, cacheURL: url)
        let thousand: Decimal = 1_000
        let nineHundred: Decimal = 900
        let ten: Decimal = 10
        let nine: Decimal = 9
        
        #expect(second.baseCode == "RUB")
        #expect(second.rates == Fixture.rates)
        #expect(second.convertToBase(thousand, from: "RUB") == thousand)
        #expect(second.convertToBase(ten, from: "USD") == nineHundred)
        #expect(second.convert(nine, from: "EUR", to: "USD") == ten)
    }
    
    @Test func brokenCacheMeansNoRatesAndSameCurrencyStillWorks() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try Data("{".utf8).write(to: url)
        let currency = manager(cacheURL: url)
        let five: Decimal = 5
        
        #expect(currency.rates == nil)
        #expect(currency.convert(five, from: "GEL", to: "GEL") == five)
        #expect(currency.convert(five, from: "GEL", to: "USD") == nil)
    }
    
    @Test func serviceKeepsOnlyKnownPositiveCurrenciesAndNeedsTheDollar() throws {
        let service = ExchangeRateService()
        let now = Date(timeIntervalSinceReferenceDate: 0)
        let json = #"{"date":"2026-11-27","usd":{"usd":1,"rub":90.5,"btc":0.00001,"eur":0.9,"xxx":5,"gel":0}}"#
        let rates = try service.decode(Data(json.utf8), now: now)
        
        #expect(Set(rates.rates.keys) == ["USD", "RUB", "EUR"])
        #expect(rates.updatedAt == Fixture.day("2026-11-27"))
        #expect(rates.nextUpdateAt == now.addingTimeInterval(12 * 60 * 60))
        #expect(throws: (any Error).self) {
            try service.decode(Data(#"{"date":"2026-11-27","usd":{"rub":90}}"#.utf8))
        }
        #expect(throws: (any Error).self) {
            try service.decode(Data(#"{"date":"bad","usd":{"usd":1}}"#.utf8))
        }
    }
}

@MainActor
struct EntryCurrencyTests {
    private func manager(entry: String?) -> CurrencyManager {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set("RUB", forKey: AppStorageKey.baseCurrency.key)
        defaults.set(entry, forKey: AppStorageKey.entryCurrency.key)
        return CurrencyManager(defaults: defaults, cacheURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
    }
    
    @Test func entryCurrencyFollowsTheMainOneUntilChosen() {
        let currency = manager(entry: nil)
        
        #expect(currency.entryCode == "RUB")
        #expect(currency.isEntryFollowingBase)
        
        currency.baseCode = "USD"
        #expect(currency.entryCode == "USD")
    }
    
    @Test func chosenEntryCurrencyStaysAndUnknownOneFallsBack() {
        let chosen = manager(entry: "EUR")
        let unknown = manager(entry: "XXZ")
        
        chosen.baseCode = "USD"
        
        #expect(chosen.entryCode == "EUR")
        #expect(!chosen.isEntryFollowingBase)
        #expect(unknown.entryCode == "RUB")
        #expect(unknown.isEntryFollowingBase)
    }
}
