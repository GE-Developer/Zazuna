//
//  AuthScreen.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct AuthScreen<Header: View, Content: View, Footer: View>: View {
    @State private var height: CGFloat = 0
    
    var isLoading = false
    var isEditing = false
    @ViewBuilder let header: Header
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer
    
    var body: some View {
        container
            .background { ScreenBackground(glow: Color.zazuna.glow) }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarRole(.editor)
    }
}

// MARK: - Builder
extension AuthScreen {
    private var container: some View {
        GeometryReader { proxy in
            ScrollView {
                stack
                    .frame(maxWidth: Metrics.authMaxWidth, minHeight: min(screenHeight(proxy), Metrics.authMaxHeight))
                    .frame(maxWidth: .infinity, minHeight: screenHeight(proxy))
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.never)
            .scrollIndicators(.hidden)
            .onChange(of: proxy.size, initial: true) { old, new in
                height = keepsHeight(from: old, to: new) ? max(height, new.height) : new.height
            }
        }
    }
    
    private var stack: some View {
        VStack(spacing: 0) {
            header
            content
                .padding(.top, Metrics.spaceXL)
                .allowsHitTesting(!isLoading)
            Spacer(minLength: Metrics.spaceXL)
            footer
        }
        .padding(.horizontal, Metrics.listMargin)
        .padding(.top, Metrics.spaceS)
        .padding(.bottom, Metrics.spaceL)
    }
}

// MARK: - Logic
extension AuthScreen {
    private func screenHeight(_ proxy: GeometryProxy) -> CGFloat {
        height > 0 ? height : proxy.size.height
    }
    
    private func keepsHeight(from old: CGSize, to new: CGSize) -> Bool {
        new.width == old.width && (isEditing || new.height > old.height)
    }
}
