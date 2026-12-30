//
//  CardRowsView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct CardRowsView<Item: Identifiable, Row: View>: View {
    @State private var isExpanded = false
    
    let items: [Item]
    var shownCount = 5
    var moreTitle = ""
    var isCollapsible = true
    var dividerInset: CGFloat? = Metrics.iconSlot + Metrics.iconSpacing
    var link: (title: String, action: @MainActor () -> Void)?
    var note: String?
    
    @ViewBuilder let row: (Item, RowPosition) -> Row
    
    private let haptics = HapticsManager.shared
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension CardRowsView {
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shownItems.enumerated()), id: \.element.id) { index, item in
                if index > 0, let dividerInset {
                    Divider()
                        .padding(.leading, dividerInset)
                }
                
                row(item, RowPosition(index: index, count: shownItems.count))
            }
            
            if hasMore {
                Button(moreTitle, action: { expand() })
                    .linkButtonStyle()
                    .pointerHighlight(.capsule)
            } else if let link {
                LinkButton(title: link.title, action: link.action)
            } else if let note {
                Text(note)
                    .font(.footnote)
                    .foregroundStyle(Color.zazuna.secondaryText)
                    .padding(.top, Metrics.spaceS)
            }
        }
    }
}

// MARK: - Logic
extension CardRowsView {
    private var hasMore: Bool {
        isCollapsible && !isExpanded && items.count > shownCount
    }
    
    private var shownItems: [Item] {
        hasMore ? Array(items.prefix(shownCount)) : items
    }
    
    private func expand() {
        isExpanded = true
        haptics.play(.selection)
    }
}
