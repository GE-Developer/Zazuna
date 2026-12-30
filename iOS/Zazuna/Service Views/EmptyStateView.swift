//
//  EmptyStateView.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct EmptyStateView<Action: View>: View {
    var image: Image?
    var isVivid = false
    let title: String
    var message: String?
    
    @ViewBuilder let action: Action
    
    private let imageSize: CGFloat = 36
    private let logoSize: CGFloat = 64
    private let topInset: CGFloat = 32
    
    var body: some View {
        content
            .listRowBackground(Color.zazuna.clear)
    }
}

extension EmptyStateView where Action == EmptyView {
    init(image: Image? = nil, isVivid: Bool = false, title: String, message: String? = nil) {
        self.init(image: image, isVivid: isVivid, title: title, message: message) { EmptyView() }
    }
}

extension EmptyStateView where Action == AddCircleButton {
    init(title: String, message: String, actionTitle: String, action: @escaping @MainActor () -> Void) {
        self.init(title: title, message: message) { AddCircleButton(title: actionTitle, action: action) }
    }
}

// MARK: - Builder
extension EmptyStateView {
    private var content: some View {
        VStack(spacing: Metrics.blockSpacing) {
            icon
                .padding(.bottom, Metrics.spaceXS)
            
            VStack(spacing: Metrics.labelGap) {
                Text(title)
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                
                if let message {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(Color.zazuna.secondaryText)
                }
            }
            .foregroundStyle(Color.zazuna.mainText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            
            action
                .padding(.top, Metrics.spaceS)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.cardInset)
        .padding(.top, topInset)
        .padding(.bottom, Metrics.blockSpacing)
        .cascadeRow()
    }
    
    @ViewBuilder
    private var icon: some View {
        if let image {
            image
                .font(.system(size: imageSize, weight: .medium))
                .foregroundStyle(Color.zazuna.accent)
                .accessibilityHidden(true)
        } else {
            BrandLogo(size: logoSize)
                .saturation(isVivid ? 1 : 0.75)
                .opacity(isVivid ? 1 : 0.5)
        }
    }
}
