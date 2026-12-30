//
//  FlowMarkerView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct FlowMarkerView: View {
    let marker: FlowMarker
    let color: ShareColor
    
    private let size: CGFloat = 8
    
    var body: some View {
        content
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension FlowMarkerView {
    @ViewBuilder
    private var content: some View {
        switch marker {
        case .dot: Circle().fill(Color.zazuna.share(color))
        case .square: RoundedRectangle(cornerRadius: size * Metrics.pictureCornerShare).fill(Color.zazuna.share(color))
        }
    }
}
