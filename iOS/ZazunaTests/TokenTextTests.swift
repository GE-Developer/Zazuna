//
//  TokenTextTests.swift
//  ZazunaTests
//
//  Created by GE-Developer
//

import Foundation
import Testing

struct TokenTextTests {
    private let formatter = FactFormatter(locale: Locale(identifier: "en_US"), calendar: Fixture.calendar)
    private let spent = FactValue.money(MoneyValue(amount: Decimal(string: "412.5") ?? 0, code: "GEL"))
    private let visits = FactValue.count(18)
    
    @Test func tokensAreFilledFromTheValues() {
        let segments = TokenText.segments("Cafes took {f1} in {f2} visits.", values: ["f1": spent, "f2": visits], formatter: formatter)
        
        #expect(segments == [.text("Cafes took "), isolated(spent), .text(" in "), isolated(visits), .text(" visits.")])
    }
    
    @Test func dayTokensAreFilledToo() {
        let day = FactValue.day("2026-12-14")
        let segments = TokenText.segments("Paid on {d3}, not {x3}.", values: ["d3": day], formatter: formatter)
        
        #expect(segments == [.text("Paid on "), isolated(day), .text(", not {x3}.")])
    }
    
    @Test func onlyTheCitedValuesAreKept() {
        let values = ["f1": spent, "f2": visits, "d3": FactValue.day("2026-12-14")]
        
        #expect(TokenText.cited(in: ["Spent {f1}.", "On {d3}, {f9}."], of: values) == ["f1": spent, "d3": .day("2026-12-14")])
        #expect(TokenText.cited(in: ["Spent f1."], of: values).isEmpty)
    }
    
    @Test func unknownTokensAreDropped() {
        let segments = TokenText.segments("Spent {f1}{f9} on {f7}.", values: ["f1": spent], formatter: formatter)
        
        #expect(segments == [.text("Spent "), isolated(spent), .text(" on .")])
    }
    
    @Test func everyValueIsIsolated() {
        let segments = TokenText.segments("{f1} {f2}", values: ["f1": spent, "f2": visits], formatter: formatter)
        let values = segments.compactMap { segment -> String? in
            guard case .value(let value) = segment else { return nil }
            return value
        }
        
        #expect(values.count == 2)
        #expect(values.allSatisfy { $0.hasPrefix("\u{2068}") && $0.hasSuffix("\u{2069}") })
    }
    
    @Test func textThatLooksLikeMarkdownStaysPlain() {
        let text = "**Cafes** [open](https://example.com) `code` _now_ {not a token}"
        
        #expect(TokenText.segments(text, values: ["f1": spent], formatter: formatter) == [.text(text)])
    }
    
    @Test func plainTextJoinsTheSegments() {
        let segments = TokenText.segments("Cafes took {f1}.", values: ["f1": spent], formatter: formatter)
        
        #expect(TokenText.plain(segments) == "Cafes took \u{2068}" + formatter.string(spent) + "\u{2069}.")
        #expect(TokenText.withoutMarks(TokenText.plain(segments)) == "Cafes took " + formatter.string(spent) + ".")
    }
    
    private func isolated(_ value: FactValue) -> TokenSegment {
        .value("\u{2068}" + formatter.string(value) + "\u{2069}")
    }
}
