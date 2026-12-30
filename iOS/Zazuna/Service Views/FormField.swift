//
//  FormField.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FormField<Content: View, Accessory: View>: View {
    let title: String
    
    @ViewBuilder let content: Content
    @ViewBuilder let accessory: Accessory
    
    var body: some View {
        VStack(alignment: .leading, spacing: Metrics.labelGap) {
            caption
            content
        }
        .rowHeight(.field)
    }
}

extension FormField where Accessory == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, content: content) { EmptyView() }
    }
}

// MARK: - Builder
extension FormField {
    private var caption: some View {
        HStack(alignment: .firstTextBaseline, spacing: Metrics.spaceS) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
            
            Spacer(minLength: 0)
            
            accessory
        }
    }
}
