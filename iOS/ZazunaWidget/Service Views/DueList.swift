//
//  DueList.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DueList: View {
    let items: [DueItem]
    let rows: Int
    
    var body: some View {
        content
            .widgetCard(padding: Metrics.spaceXS)
    }
}

// MARK: - Builder
extension DueList {
    private var content: some View {
        VStack(spacing: 0) {
            ForEach(0..<rows, id: \.self) { index in
                if items.indices.contains(index) {
                    row(items[index])
                } else {
                    Color.zazuna.clear
                }
            }
        }
    }
    
    @ViewBuilder
    private func row(_ item: DueItem) -> some View {
        if let url = item.url {
            Link(destination: url) { DueRow(item: item) }
        } else {
            DueRow(item: item)
        }
    }
}
