//
//  SelectionRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct SelectionRow<Icon: View>: View {
    let title: String
    var subtitle: String?
    var subtitleLines = 1
    let isSelected: Bool
    var isLocked = false
    let action: () -> Void
    
    @ViewBuilder let icon: Icon
    
    var body: some View {
        Button(action: action) {
            content
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Builder
extension SelectionRow {
    private var content: some View {
        HStack(spacing: Metrics.spaceS) {
            ListRow(height: height) {
                icon
            } title: {
                titles
            } value: {}
            
            if isLocked {
                Image.system.lock
                    .foregroundStyle(Color.zazuna.secondaryText)
            } else if isSelected {
                Image.system.selected
                    .font(.title3)
                    .foregroundStyle(Color.zazuna.accent)
            }
        }
    }
    
    private var titles: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceXS) {
            Text(title)
                .foregroundStyle(Color.zazuna.mainText)
                .lineLimit(2)
            
            if let subtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .lineLimit(max(2, subtitleLines))
            }
        }
        .multilineTextAlignment(.leading)
    }
}

// MARK: - Logic
extension SelectionRow {
    private var height: RowHeight {
        guard subtitle != nil else { return .line }
        return subtitleLines > 1 ? .message : .lines
    }
}
