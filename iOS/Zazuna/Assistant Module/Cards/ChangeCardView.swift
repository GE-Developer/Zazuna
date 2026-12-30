//
//  ChangeCardView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ChangeCardView: View {
    let item: ChangeCardItem
    let actions: CardActions
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ChangeCardView {
    private var content: some View {
        VStack(alignment: .leading, spacing: Metrics.spaceM) {
            if let target = item.target {
                CardRowView(item: target, open: { open($0) })
            }
            
            if let title = item.title {
                CardTitle(title: title)
            }
            
            ForEach(item.lines) { ChangeLineRow(item: $0) }
            
            if let status = item.status {
                CardStatusLine(item: status)
            }
            
            if let button = item.button {
                CardButton(item: button, action: { actions.tap(item.id, $0) })
            }
        }
    }
}

// MARK: - Logic
extension ChangeCardView {
    private func open(_ ref: TargetRef) {
        if item.status == nil {
            actions.open(ref)
        } else {
            actions.edit(ref)
        }
    }
}
