//
//  ListRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ListRow<Icon: View, Title: View, Value: View>: View {
    let height: RowHeight
    var valueShare: CGFloat?
    
    @ViewBuilder let icon: Icon
    @ViewBuilder let title: Title
    @ViewBuilder let value: Value
    
    var body: some View {
        content
            .rowHeight(height)
    }
}

// MARK: - Builder
extension ListRow {
    private var content: some View {
        HStack(spacing: Metrics.iconSpacing) {
            if Icon.self != EmptyView.self {
                IconSlot(width: Metrics.iconSlot) { icon }
            }
            
            AdaptiveStack(valueShare: valueShare) {
                title
            } trailing: {
                value
            }
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
    }
}
