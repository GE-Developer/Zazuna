//
//  PaymentIconView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct PaymentIconView: View {
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.widgetRenderingMode) private var renderingMode
    
    let name: String
    let colorHex: String?
    let icon: PaymentIcon
    
    var size = Metrics.iconSlot
    
    @State private var image: CGImage?
    
    var body: some View {
        content
            .foregroundStyle(glyphColor)
            .frame(width: side, height: side)
            .accessibilityHidden(true)
            .task(id: icon) { await loadImage() }
    }
}

// MARK: - Builder
extension PaymentIconView {
    @ViewBuilder
    private var content: some View {
        switch icon {
        case .letter: letter
        case .logo(let name): logo(name)
        case .expense(let preset): symbol(preset)
        case .image: picture
        }
    }
    
    private var letter: some View {
        Text(name.prefix(1).capitalized)
            .font(.system(size: side * 0.72, weight: .bold, design: .rounded))
    }
    
    @ViewBuilder
    private var picture: some View {
        if let image = shownImage {
            Image.remote(image)
                .resizable()
                .widgetAccentedRenderingMode(.desaturated)
                .scaledToFill()
                .clipShape(.rect(cornerRadius: side * Metrics.pictureCornerShare, style: .continuous))
        } else {
            letter
        }
    }
    
    private func logo(_ name: String) -> some View {
        Image.logo(name)
            .resizable()
            .scaledToFit()
            .padding(side * 0.06)
    }
    
    private func symbol(_ preset: ExpensePreset) -> some View {
        Image.system.expense(preset)
            .font(.system(size: side * Metrics.iconSymbolScale, weight: .medium))
    }
}

// MARK: - Logic
extension PaymentIconView {
    private var side: CGFloat {
        size * scale
    }
    
    private var glyphColor: Color {
        renderingMode == .fullColor ? Color.zazuna.customGlyph(colorHex) : Color.zazuna.mainText
    }
    
    private var shownImage: CGImage? {
        guard let url = icon.imageURL else { return nil }
        return RemoteImageStore.shared.cachedImage(for: url) ?? image
    }
    
    private func loadImage() async {
        image = nil
        guard let url = icon.imageURL else { return }
        
        let loaded = await RemoteImageStore.shared.image(for: url)
        guard !Task.isCancelled else { return }
        image = loaded
    }
}
