//
//  MessageBubble.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct MessageBubble<Content: View>: View {
    var isTrailing = false
    var isWide = false
    var color = Color.zazuna.groupBackground
    
    @ViewBuilder let content: Content
    
    var body: some View {
        content
            .frame(maxWidth: isWide ? .infinity : nil, alignment: .leading)
            .padding(.horizontal, Metrics.cardInset)
            .padding(.vertical, Metrics.rowInset)
            .chatSurface(color)
            .frame(maxWidth: .infinity, alignment: isTrailing ? .trailing : .leading)
            .padding(.leading, isTrailing ? Metrics.hitTarget : 0)
    }
}
