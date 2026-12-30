//
//  ChatRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChatRow: View {
    let item: ChatRowItem
    
    private let dotSize: CGFloat = 8
    
    var body: some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.label)
            .accessibilityAddTraits(item.isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension ChatRow {
    private var content: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.spaceS) {
            Text(item.title)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack(spacing: Metrics.labelGap) {
                if item.isUnseen {
                    Circle()
                        .fill(Color.zazuna.accent)
                        .frame(width: dotSize, height: dotSize)
                }
                
                Text(item.date)
                    .font(.subheadline)
                    .foregroundStyle(item.isSelected ? Color.zazuna.mainText : Color.zazuna.secondaryText)
                    .fixedSize()
            }
        }
        .rowHeight(.line)
    }
}
