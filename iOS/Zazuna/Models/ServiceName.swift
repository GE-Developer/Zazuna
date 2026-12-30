//
//  ServiceName.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ServiceName {
    var key: String {
        words.joined()
    }
    
    var baseKey: String {
        guard let last = words.dropFirst().lastIndex(where: { !Self.isPlan($0) }) ?? words.indices.first else { return "" }
        return words[...last].joined()
    }
    
    private let words: [String]
    
    private static let planWords = Set([
        "premium", "family", "plus", "pro", "max", "ultra", "ultimate", "essential", "extra", "basic", "standard", "lite",
        "student", "duo", "individual", "team", "business", "nitro", "gb", "tb", "subscription", "membership", "plan",
        "премиум", "плюс", "про", "семейная", "семейный", "подписка"
    ].map(\.folded))
    
    init(_ text: String) {
        let all = text.folded
            .replacing("+", with: " plus ")
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
        words = all.count > 1 && all.first == "the" ? Array(all.dropFirst()) : all
    }
    
    private static func isPlan(_ word: String) -> Bool {
        planWords.contains(word) || word.first?.isNumber == true
    }
}
