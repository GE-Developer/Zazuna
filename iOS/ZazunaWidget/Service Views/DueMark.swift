//
//  DueMark.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct DueMark: View {
    let due: PaymentDue
    let moreCount: Int
    let size: CGFloat
    
    var body: some View {
        content
    }
}

// MARK: - Builder
extension DueMark {
    private var content: some View {
        HStack(spacing: 1) {
            PaymentIconView(
                name: due.name,
                colorHex: due.colorHex,
                icon: due.icon,
                size: size
            )
            .widgetAccentable()
            
            if moreCount > 0 {
                Text(verbatim: "+\(moreCount)")
                    .font(.system(size: size * 0.6, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.zazuna.mainText)
                    .fitsOneLine(scale: Metrics.glyphScale)
                    .fixedSize()
            }
        }
    }
}
