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
        VStack(alignment: .leading, spacing: 6) {
            caption
            content
        }
        .rowHeight(.field)
    }
}

// MARK: - Builder
extension FormField {
    private var caption: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.zazuna.secondaryText)
            
            Spacer(minLength: 0)
            
            accessory
        }
    }
}

extension FormField where Accessory == EmptyView {
    init(title: String, @ViewBuilder content: () -> Content) {
        self.init(title: title, content: content) { EmptyView() }
    }
}
