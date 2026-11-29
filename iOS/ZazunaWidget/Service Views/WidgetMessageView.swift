//
//  WidgetMessageView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import WidgetKit

struct WidgetMessageView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetContentMargins) private var margins
    
    let kind: WidgetMessage
    let date: Date
    
    var body: some View {
        content
            .accessibilityElement(children: .combine)
            .widgetURL(kind.url)
            .widgetLight(glow, at: date)
    }
}

// MARK: - Builder
extension WidgetMessageView {
    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: IconLabel(title: kind.title, image: image)
        default: full
        }
    }
    
    private var full: some View {
        VStack(spacing: 8) {
            tile
            
            ViewThatFits(in: .vertical) {
                VStack(spacing: 2) {
                    fullTitle
                    Text(kind.message)
                        .font(.caption)
                }
                
                fullTitle
            }
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.center)
        }
        .padding(margins)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var fullTitle: some View {
        Text(kind.title)
            .font(.subheadline.bold())
    }
    
    private var tile: some View {
        image
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(kind == .locked ? Color.zazuna.white : Color.zazuna.onAccent)
            .frame(width: 46, height: 46)
            .background { tileFill }
            .widgetAccentable()
    }
    
    private var tileFill: some View {
        RoundedRectangle(cornerRadius: 13, style: .continuous)
            .fill(tileStyle)
            .fullColorOnly()
    }
    
    private var rectangularTitle: some View {
        IconLabel(title: kind.title, image: image)
            .font(.headline)
            .widgetAccentable()
    }
    
    private var circular: some View {
        ZStack {
            AccessoryWidgetBackground()
            image
                .font(.title2)
        }
    }
    
    private var rectangular: some View {
        ViewThatFits(in: .vertical) {
            VStack(alignment: .leading, spacing: 1) {
                rectangularTitle
                Text(kind.message)
                    .font(.footnote)
            }
            
            rectangularTitle
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Logic
extension WidgetMessageView {
    private var image: Image {
        switch kind {
        case .locked: Image.system.premium
        case .empty: Image.system.allPaid
        }
    }
    
    private var tileStyle: AnyShapeStyle {
        switch kind {
        case .locked: AnyShapeStyle(Gradient.premiumFill)
        case .empty: AnyShapeStyle(Color.zazuna.accent)
        }
    }
    
    private var glow: [Color] {
        switch kind {
        case .locked: Color.zazuna.premiumGlow
        case .empty: Color.zazuna.glow
        }
    }
}
