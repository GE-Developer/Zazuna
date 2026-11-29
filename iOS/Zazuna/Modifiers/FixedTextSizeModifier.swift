//
//  FixedTextSizeModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI
import UIKit

struct FixedTextSizeModifier: ViewModifier {
    @Environment(\.layoutDirection) private var layoutDirection
    
    func body(content: Content) -> some View {
        content
            .dynamicTypeSize(.large)
            .background {
                FixedTextSizeBridge(direction: UITraitEnvironmentLayoutDirection(layoutDirection))
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

// MARK: - Bridge
private struct FixedTextSizeBridge: UIViewRepresentable {
    let direction: UITraitEnvironmentLayoutDirection
    
    func makeUIView(context: Context) -> FixedTextSizeBridgeView {
        FixedTextSizeBridgeView()
    }
    
    func updateUIView(_ uiView: FixedTextSizeBridgeView, context: Context) {
        uiView.direction = direction
    }
}

// MARK: - Bridge View
private final class FixedTextSizeBridgeView: UIView {
    var direction = UITraitEnvironmentLayoutDirection.unspecified {
        didSet { lockTraits() }
    }
    
    private weak var lockedWindow: UIWindow?
    private weak var lockedScene: UIWindowScene?
    private var lockedDirection = UITraitEnvironmentLayoutDirection.unspecified
    
    override func didMoveToWindow() {
        super.didMoveToWindow()
        lockTraits()
    }
    
    private func lockTraits() {
        guard let window else { return }
        
        let isNewDirection = direction != lockedDirection
        lockedDirection = direction
        
        if window !== lockedWindow || isNewDirection {
            lockedWindow = window
            apply(to: &window.traitOverrides)
        }
        
        guard let scene = window.windowScene, scene !== lockedScene || isNewDirection else { return }
        
        lockedScene = scene
        apply(to: &scene.traitOverrides)
    }
    
    private func apply(to overrides: inout UITraitOverrides) {
        overrides.preferredContentSizeCategory = .large
        
        guard direction != .unspecified else { return }
        overrides.layoutDirection = direction
    }
}
