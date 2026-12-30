//
//  LanguageTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct LanguageTests {
    private func bundle(with ids: [String]) throws -> Bundle {
        let folder = try TestPlace.folder()
        
        for id in ids {
            try FileManager.default.createDirectory(at: folder.appending(path: "\(id).lproj"), withIntermediateDirectories: true)
        }
        
        return try #require(Bundle(url: folder))
    }
    
    private func lproj(_ id: String, in folder: URL, strings: [String: String]) throws -> Bundle {
        let url = folder.appending(path: "\(id).lproj")
        let table = try PropertyListSerialization.data(fromPropertyList: strings, format: .binary, options: 0)
        
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try table.write(to: url.appending(path: "Localizable.strings"))
        return try #require(Bundle(url: url))
    }
    
    private func russianText() throws -> (String.LocalizationValue) -> String {
        let folder = try TestPlace.folder()
        let english = try lproj("en", in: folder, strings: ["Test.english": "Only English", "Test.both": "English", "Test.greeting %@": "Hello, %@"])
        let russian = try lproj("ru", in: folder, strings: ["Test.both": "Русский"])
        let locale = Locale(identifier: "ru_RU")
        
        return { LanguageManager.localized($0, bundle: russian, fallback: english, locale: locale) }
    }
    
    @Test func listDropsBaseAndKeepsOneOrderForEveryCurrentLanguage() throws {
        let bundle = try bundle(with: ["Base", "en", "ru", "ar", "de", "zh-Hant", "pt-BR"])
        let languages = Language.available(in: bundle, current: "ru")
        let names = languages.map(\.name)
        
        #expect(languages.count == 6)
        #expect(!languages.map(\.id).contains("Base"))
        #expect(names == names.sorted { $0.localizedStandardCompare($1) == .orderedAscending })
        #expect(Language.available(in: bundle, current: "ar").map(\.id) == languages.map(\.id))
        #expect(languages.allSatisfy { !$0.localizedName.isEmpty })
    }
    
    @Test func namesAreNativeWithTheCurrentLanguageAsSubtitle() {
        let arabic = Language(id: "ar", current: "ru")
        let portuguese = Language(id: "pt-BR", current: "en")
        
        #expect(arabic.name == "العربية")
        #expect(arabic.localizedName == "Арабский")
        #expect(portuguese.name == "Português (Brasil)")
        #expect(Language(id: "zh-Hant", current: "en").name == "繁體中文")
        #expect(Language.nativeName(of: "ru") == "Русский")
    }
    
    @Test func everyCatalogLanguageHasANativeName() {
        let ids = Catalog.languages
        
        #expect(ids.count > 2)
        
        for id in ids {
            let name = Language.nativeName(of: id)
            #expect(!name.isEmpty && name != id, "\(id)")
        }
    }
    
    @Test func catalogHasNoRegionalDuplicates() {
        let ids = Catalog.languages
        let codes = ids.filter { !$0.hasPrefix("zh-") }.map { Locale.Language(identifier: $0).languageCode?.identifier ?? $0 }
        
        #expect(codes.count == Set(codes).count)
    }
    
    @Test func onlyArabicHebrewPersianAndUrduAreRightToLeft() {
        let ids = Catalog.languages
        
        #expect(Set(ids.filter(Language.isRightToLeft)) == ["ar", "he", "fa", "ur"])
    }
    
    @Test(arguments: [("he", true), ("ur", true), ("fa", true), ("ar", false), ("ru", false), ("en", false)])
    func signMovesBesideTheUnitOnlyInHebrewUrduAndPersian(id: String, isBesideUnit: Bool) {
        let appLocale = LanguageManager.makeLocale(for: id, base: Locale(identifier: "en_GE"))
        
        #expect(SignPlacement(locale: Locale(identifier: id)).isBesideUnit == isBesideUnit)
        #expect(SignPlacement(locale: appLocale).isBesideUnit == isBesideUnit)
    }
    
    @Test func localeKeepsTheDeviceRegionAndTheLanguageScript() {
        let chinese = LanguageManager.makeLocale(for: "zh-Hant", base: Locale(identifier: "en_GE"))
        let serbian = LanguageManager.makeLocale(for: "sr", base: Locale(identifier: "ru_RU"))
        let arabic = LanguageManager.makeLocale(for: "ar", base: Locale(identifier: "en_GE"))
        
        #expect(chinese.language.languageCode == "zh")
        #expect(chinese.language.script == "Hant")
        #expect(chinese.region == "GE")
        #expect(serbian.language.languageCode == "sr")
        #expect(serbian.language.script == "Cyrl")
        #expect(serbian.region == "RU")
        #expect(arabic.language.characterDirection == .rightToLeft)
        #expect(arabic.region == "GE")
    }
    
    @Test func missingTranslationsFallBackToEnglish() throws {
        let text = try russianText()
        
        #expect(text("Test.english") == "Only English")
        #expect(text("Test.both") == "Русский")
        #expect(text("Test.missing") == "Test.missing")
    }
    
    @Test func englishFallbackFormatsItsArguments() throws {
        let text = try russianText()
        let name = "Anna"
        
        #expect(text("Test.greeting \(name)") == "Hello, Anna")
        #expect(text("\(3) Test.missing") == "3 Test.missing")
    }
    
    @Test func arabicAmountsParseAndRoundTrip() throws {
        let parser = AmountParser(locale: Locale(identifier: "ar_GE"))
        let amount = try #require(parser.amount(from: "١٢٣٫٤٥"))
        
        #expect(amount == Decimal(string: "123.45"))
        #expect(parser.text(from: amount) == "١٢٣٫٤٥")
        #expect(parser.amount(from: parser.text(from: amount)) == amount)
        #expect(parser.sanitized("١٬٢٣٤٫٥٦٧", fractionDigits: 2) == "١٢٣٤٫٥٦")
        #expect(parser.sanitized("12.5", fractionDigits: 2) == "١٢٫٥")
        #expect(parser.amount(from: "12.5") == Decimal(string: "12.5"))
    }
    
    @Test(arguments: [
        ("fa_IR", "۱۲۳٫۴۵"),
        ("hi_IN", "१२३.४५"),
        ("bn_BD", "১২৩.৪৫"),
        ("en_US", "١٢٣٫٤٥")
    ])
    func nativeDigitsParseInAnyLocale(locale: String, text: String) {
        #expect(AmountParser(locale: Locale(identifier: locale)).amount(from: text) == Decimal(string: "123.45"))
    }
    
    @Test func nonDecimalDigitsAreRejected() {
        let parser = AmountParser(locale: Locale(identifier: "en_US"))
        
        #expect(parser.amount(from: "²5") == nil)
        #expect(parser.amount(from: "①") == nil)
        #expect(parser.amount(from: "0\u{301}") == nil)
        #expect(parser.amount(from: "1\u{301}2") == nil)
        #expect(parser.sanitized("1²3", fractionDigits: 2) == "13")
        #expect(parser.sanitized("1\u{301}2", fractionDigits: 2) == "2")
    }
    
    @Test func groupingMarksAreReadLikeSanitizing() {
        let english = AmountParser(locale: Locale(identifier: "en_US"))
        let russian = AmountParser(locale: Locale(identifier: "ru_RU"))
        let arabic = AmountParser(locale: Locale(identifier: "ar_GE"))
        
        #expect(english.amount(from: "1,000") == Decimal(1000))
        #expect(english.amount(from: "1,000,000") == Decimal(1_000_000))
        #expect(english.amount(from: "1,000.5") == Decimal(string: "1000.5"))
        #expect(english.amount(from: "1,5") == Decimal(string: "1.5"))
        #expect(russian.amount(from: "1.000,5") == Decimal(string: "1000.5"))
        #expect(arabic.amount(from: "١٬٢٣٤٫٥") == Decimal(string: "1234.5"))
        #expect(russian.amount(from: "1.2,3") == nil)
        #expect(russian.amount(from: "1.2.3") == nil)
        #expect(english.amount(from: "12.") == Decimal(12))
    }
    
    @Test(arguments: [("en_US", "1000", "1"), ("ru_RU", "1", "1000"), ("ar_GE", "1000", "1000"), ("fa_IR", "1000", "1000")])
    func everyListedAmountIsReadLikeItsSanitizedText(locale: String, comma: String, dot: String) throws {
        let parser = AmountParser(locale: Locale(identifier: locale))
        let numbers = [
            "1,000": comma, "1.000": dot, "1,000,000": "1000000", "1.000.000": "1000000", "1,000.5": "1000.5", "1.000,5": "1000.5",
            "12,5": "12.5", "12.5": "12.5", "0,99": "0.99", ".5": "0.5", "١٬٢٣٤٫٥": "1234.5", "۱۲۳٫۴۵": "123.45", "1 234,56": "1234.56"
        ]
        
        for (text, number) in numbers {
            let amount = try #require(Decimal(string: number))
            
            #expect(parser.amount(from: text) == amount, "\(text)")
            #expect(parser.amount(from: parser.sanitized(text, fractionDigits: 6)) == amount, "\(text)")
        }
    }
    
    @Test(arguments: ["en_US", "ru_RU", "ar_GE", "fa_IR"])
    func brokenAmountsAreRefused(locale: String) {
        let parser = AmountParser(locale: Locale(identifier: locale))
        
        #expect(parser.amount(from: "12a") == nil)
        #expect(parser.amount(from: "1.2.3") == nil)
    }
    
    @Test(arguments: ["ar_SA", "fa_IR", "en_US", "ru_RU", "de_DE"])
    func csvNumbersUseLatinDigitsAndADotOrComma(locale: String) {
        let builder = CSVBuilder(locale: Locale(identifier: locale))
        let mark = Locale(identifier: locale).decimalSeparator == "," ? "," : "."
        
        #expect(builder.number(Decimal(string: "-1234.5")!) == "-1234\(mark)5")
    }
}

struct CapitalizedFirstTests {
    @Test func georgianHasNoCapitals() {
        #expect("ნოემბერი 2025".capitalizedFirst(with: Locale(identifier: "ka")) == "ნოემბერი 2025")
    }
    
    @Test func casedScriptsGetCapitalFirstLetter() {
        #expect("ноябрь 2025".capitalizedFirst(with: Locale(identifier: "ru")) == "Ноябрь 2025")
        #expect("istanbul".capitalizedFirst(with: Locale(identifier: "tr")) == "İstanbul")
        #expect("ﬂorida".capitalizedFirst(with: Locale(identifier: "en")) == "Florida")
    }
    
    @Test func georgianMonthTitleKeepsLetters() {
        let locale = Locale(identifier: "ka")
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.dateFormat = "LLLL"
        let name = formatter.string(from: calendar.date(from: DateComponents(year: 2025, month: 11, day: 1))!)
        let title = name.capitalizedFirst(with: locale)
        #expect(title == name)
        #expect(!title.unicodeScalars.contains { (0x1C90...0x1CBF).contains($0.value) })
    }
}
