//
//  TintedSymbol.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct TintedSymbol: View {
    let image: Image
    var size = Metrics.heroSymbolSlot
    
    var body: some View {
        image
            .font(.system(size: size * Metrics.symbolScale, weight: .medium))
            .foregroundStyle(Color.zazuna.accent)
            .frame(width: size, height: size)
            .background(Color.zazuna.accent.opacity(Metrics.tintOpacity), in: .rect(cornerRadius: size * Metrics.symbolCornerShare))
            .accessibilityHidden(true)
    }
}
