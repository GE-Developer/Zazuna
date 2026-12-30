//
//  TurnFailureRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TurnFailureRow: View {
    let item: TurnFailureItem
    let action: @MainActor () -> Void
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension TurnFailureRow {
    private var content: some View {
        MessageBubble {
            VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
                texts
                
                if let actionTitle = item.actionTitle {
                    Button(actionTitle, action: action)
                        .linkButtonStyle()
                        .pointerHighlight(.capsule)
                }
            }
        }
    }
    
    private var texts: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXXS) {
            title
            
            if let reason = item.reason {
                Text(reason)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
        }
        .multilineTextAlignment(.leading)
        .accessibilityElement(children: .combine)
    }
    
    @ViewBuilder
    private var title: some View {
        if item.isQuiet {
            Text(item.title)
                .font(.subheadline)
                .foregroundStyle(Color.zazuna.secondaryText)
        } else {
            Label {
                Text(item.title)
            } icon: {
                Image.system.warningSign
                    .foregroundStyle(Color.zazuna.warning)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.zazuna.mainText)
        }
    }
}
