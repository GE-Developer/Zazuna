//
//  CardStatusLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardStatusLine: View {
    let item: CardStatusItem
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
    }
}

// MARK: - Builder
extension CardStatusLine {
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.labelGap) {
            if item.isDone {
                Image.system.checkmark
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.zazuna.income)
                    .accessibilityHidden(true)
            }
            
            Text(item.text)
                .font(.subheadline.weight(item.isDone ? .medium : .regular))
                .foregroundStyle(item.isDone ? Color.zazuna.mainText : Color.zazuna.secondaryText)
        }
    }
}
