//
//  RecordMatcherTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Testing

struct RecordMatcherTests {
    private func finds(_ word: String, in text: String) -> Bool {
        RecordMatcher(words: [word]).matches([text])
    }
    
    @Test(arguments: [
        ("grocer", "Groceries"),
        ("cafe", "Café Étoile"),
        ("taxi", "Taxi 24"),
        ("yandex go", "Yandex Go, airport"),
        ("такси", "Ночное такси"),
        ("продукт", "Продукты"),
        ("택시", "택시비")
    ])
    func aLongWordMatchesTheStartOfAWord(word: String, text: String) {
        #expect(finds(word, in: text))
    }
    
    @Test(arguments: [
        ("bar", "Barcelona"),
        ("bar", "Embargo"),
        ("чай", "Чайная"),
        ("yandex go", "Yandex Gold"),
        ("argo", "Embargo"),
        ("кси", "Такси")
    ])
    func aShortWordIsAWholeWordAndNothingMatchesTheMiddle(word: String, text: String) {
        #expect(!finds(word, in: text))
    }
    
    @Test func aShortWordFindsItselfAnywhereInTheText() {
        #expect(["Bar Tbilisi", "Wine bar", "BAR", "Wine-bar, 24"].allSatisfy { finds("bar", in: $0) })
        #expect(finds("чай", in: "Зелёный чай"))
        #expect(finds("24", in: "Taxi 24"))
    }
    
    @Test(arguments: [
        ("コーヒー", "スターバックスコーヒー"),
        ("茶", "緑茶専門店"),
        ("咖啡", "星巴克咖啡店"),
        ("กาแฟ", "ร้านกาแฟสด")
    ])
    func scriptsWithoutSpacesMatchAnywhere(word: String, text: String) {
        #expect(finds(word, in: text))
        #expect(!finds(text, in: word))
    }
    
    @Test(arguments: ["تاكسي", "التاكسي"], ["تاكسي المطار", "سيارة التاكسي"])
    func theArabicArticleChangesNothing(word: String, text: String) {
        #expect(finds(word, in: text))
        #expect(!finds(word, in: "مقهى"))
    }
    
    @Test(arguments: [
        ("wifi", "Wi-Fi at home"),
        ("wi-fi", "WiFi"),
        ("mcdonalds", "Lunch, McDonald's"),
        ("yandexgo", "Yandex Go")
    ])
    func aNameSpelledTogetherOrApartIsOneName(word: String, text: String) {
        #expect(finds(word, in: text))
    }
    
    @Test func aNameSpelledTogetherEndsWithAWord() {
        #expect(!finds("bars", in: "Bar Soho"))
        #expect(!finds("wifi", in: "Wi-Fidelity"))
    }
    
    @Test func anyWordInAnyTextIsEnough() {
        let matcher = RecordMatcher(words: ["bolt", "taxi"])
        
        #expect(matcher.matches(["", "Airport taxi"]))
        #expect(!matcher.matches(["Nikora", "Food"]))
        #expect(!matcher.matches([]))
    }
    
    @Test(arguments: ["☕️", "☕", " ☕️ "])
    func anEmojiIsFoundInEitherOfItsStyles(word: String) {
        #expect(finds(word, in: "Кофе ☕️"))
        #expect(finds(word, in: "Кофе ☕"))
        #expect(!finds(word, in: "Кофе"))
        #expect(!finds(word, in: "Кофе 🍵"))
    }
    
    @Test func aSymbolStandsBesideAWord() {
        let matcher = RecordMatcher(words: ["☕️", "tea"])
        
        #expect(matcher.matches(["Breakfast ☕"]))
        #expect(matcher.matches(["Green tea"]))
        #expect(!matcher.matches(["Breakfast"]))
    }
    
    @Test func onlyBlankWordsAreNoWords() {
        #expect(RecordMatcher(words: []).isEmpty)
        #expect(RecordMatcher(words: ["", "  ", "\n", "\u{FE0F}"]).isEmpty)
        #expect(!RecordMatcher(words: [""]).matches(["", "Tea"]))
        #expect(!RecordMatcher(words: ["—"]).isEmpty)
        #expect(!RecordMatcher(words: ["", "—"]).matches(["Tea"]))
    }
}
