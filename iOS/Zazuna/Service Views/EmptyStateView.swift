//
//  EmptyStateView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct EmptyStateView<Action: View>: View {
    var image: Image?
    let title: String
    let message: String
    
    @ViewBuilder let action: Action
    
    var body: some View {
        content
    }
}

extension EmptyStateView where Action == EmptyView {
    init(image: Image? = nil, title: String, message: String) {
        self.init(image: image, title: title, message: message) { EmptyView() }
    }
}

extension EmptyStateView where Action == AddCircleButton {
    init(title: String, message: String, actionTitle: String, action: @escaping () -> Void) {
        self.init(title: title, message: message) { AddCircleButton(title: actionTitle, action: action) }
    }
}

// MARK: - Builder
extension EmptyStateView {
    private var content: some View {
        VStack(spacing: Metrics.blockSpacing) {
            icon
                .padding(.bottom, 4)
            
            VStack(spacing: 6) {
                Text(title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Color.zazuna.secondaryText)
            }
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            
            action
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.cardInset)
        .padding(.top, topInset)
        .padding(.bottom, Metrics.blockSpacing)
    }
    
    @ViewBuilder
    private var icon: some View {
        if let image {
            image
                .font(.system(size: 36, weight: .medium))
                .foregroundStyle(Color.zazuna.accent)
                .accessibilityHidden(true)
        } else {
            BrandLogo(size: logoSize)
                .saturation(0.75)
                .opacity(0.5)
        }
    }
}

// MARK: - Logic
extension EmptyStateView {
    private var logoSize: CGFloat {
        64
    }
    
    private var topInset: CGFloat {
        32
    }
}
