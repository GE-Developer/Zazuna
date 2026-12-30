//
//  WordsBubble.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct WordsBubble: View {
    let item: WordsItem
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension WordsBubble {
    @ViewBuilder
    private var content: some View {
        if item.points.isEmpty {
            bubble
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(item.label)
        } else {
            bubble
                .accessibilityElement(children: .contain)
        }
    }
    
    private var bubble: some View {
        MessageBubble(isWide: !item.points.isEmpty) {
            VStack(alignment: .leading, spacing: Metrics.spaceM) {
                if !item.paragraphs.isEmpty {
                    paragraphs
                }
                
                ForEach(item.points) { PointView(item: $0) }
                
                if let disclaimer = item.disclaimer {
                    Text(disclaimer)
                        .font(.footnote)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
            .multilineTextAlignment(.leading)
            .textSelection(.enabled)
        }
    }
    
    private var paragraphs: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceS) {
            ForEach(Array(item.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                Text(Self.attributed(paragraph, font: font))
                    .font(font)
            }
        }
        .foregroundStyle(Color.zazuna.mainText)
    }
}

// MARK: - Logic
extension WordsBubble {
    private var font: Font {
        item.leads ? .headline : .body
    }
    
    static func attributed(_ segments: [TokenSegment], font: Font) -> AttributedString {
        segments.reduce(into: AttributedString()) { text, segment in
            switch segment {
            case .text(let plain):
                text += AttributedString(plain)
            case .value(let value):
                var part = AttributedString(value)
                part.font = font.weight(.semibold).monospacedDigit()
                text += part
            }
        }
    }
}
