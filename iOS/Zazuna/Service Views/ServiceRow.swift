//
//  ServiceRow.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ServiceRow: View {
    let service: ServicePreset
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension ServiceRow {
    private var content: some View {
        HStack(spacing: Metrics.spaceS) {
            ListRow(height: .avatar) {
                PaymentIconView(name: service.name, colorHex: service.colorHex, icon: service.icon)
            } title: {
                Text(service.name)
                    .fontWeight(.medium)
                    .foregroundStyle(Color.zazuna.mainText)
                    .lineLimit(2)
            } value: {}
            
            Image.system.plus
                .fontWeight(.bold)
                .foregroundStyle(Color.zazuna.customGlyph(service.colorHex))
        }
    }
}
