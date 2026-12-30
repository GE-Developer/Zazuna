//
//  TokenText.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

enum TokenText {
    private static let isolateStart = "\u{2068}"
    private static let isolateEnd = "\u{2069}"
    
    static func segments(_ text: String, values: [String: FactValue], formatter: FactFormatter) -> [TokenSegment] {
        var segments: [TokenSegment] = []
        var plain = ""
        var position = text.startIndex
        
        for match in matches(in: text) {
            plain += text[position..<match.range.lowerBound]
            position = match.range.upperBound
            guard let value = values[match.id] else { continue }
            
            if !plain.isEmpty {
                segments.append(.text(plain))
            }
            plain = ""
            segments.append(.value(isolateStart + formatter.string(value) + isolateEnd))
        }
        
        plain += text[position...]
        if !plain.isEmpty {
            segments.append(.text(plain))
        }
        return segments
    }
    
    static func plain(_ segments: [TokenSegment]) -> String {
        segments.map { segment in
            switch segment {
            case .text(let text), .value(let text): text
            }
        }
        .joined()
    }
    
    static func cited(in texts: [String], of values: [String: FactValue]) -> [String: FactValue] {
        let ids = Set(texts.flatMap { matches(in: $0) }.map(\.id))
        return values.filter { ids.contains($0.key) }
    }
    
    static func withoutMarks(_ text: String) -> String {
        text.replacing(isolateStart, with: "").replacing(isolateEnd, with: "")
    }
    
    private static func matches(in text: String) -> [(range: Range<String.Index>, id: String)] {
        text.matches(of: /\{([df][0-9]+)\}/).map { (range: $0.range, id: String($0.output.1)) }
    }
}
