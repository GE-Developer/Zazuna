//
//  TintedIcon.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TintedIcon: View {
    let image: Image
    let color: ShareColor
    
    var size = Metrics.iconSlot
    
    var body: some View {
        image
            .font(.system(size: size * Metrics.iconSymbolScale, weight: .medium))
            .foregroundStyle(Color.zazuna.share(color))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
