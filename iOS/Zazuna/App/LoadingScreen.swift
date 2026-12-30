//
//  LoadingScreen.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct LoadingScreen: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    @State private var isStatusShown = false
    
    let isRestoring: Bool
    let title: String
    let count: Int
    let countText: String
    
    var body: some View {
        content
            .ignoresSafeArea()
            .task(id: isRestoring) { await showStatus() }
    }
}

// MARK: - Builder
extension LoadingScreen {
    private var content: some View {
        GeometryReader { proxy in
            ZStack {
                background
                logo(width: min(proxy.size.width - Metrics.listMargin * 2, Metrics.authMaxWidth))
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
    
    private var background: some View {
        Color.zazuna.background
            .overlay {
                if isRestoring {
                    ScreenBackground(glow: Color.zazuna.glow)
                        .transition(.opacity)
                }
            }
            .accessibilityHidden(true)
    }
    
    private func logo(width: CGFloat) -> some View {
        Image.launchLogo
            .accessibilityHidden(true)
            .overlay(alignment: .bottom) {
                if isStatusShown {
                    status
                        .frame(width: width)
                        .alignmentGuide(.bottom) { $0[.top] - Metrics.spaceXL }
                        .transition(statusTransition)
                }
            }
    }
    
    private var status: some View {
        VStack(spacing: 0) {
            ProgressView()
                .tint(Color.zazuna.secondaryText)
            
            Text(title)
                .font(.headline)
                .foregroundStyle(Color.zazuna.mainText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Metrics.spaceM)
            
            Text(countText)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.zazuna.secondaryText)
                .monospacedDigit()
                .fitsOneLine()
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(count)))
                .animation(.zazuna(reduceMotion: reduceMotion), value: count)
                .animation(.feedback) { $0.opacity(count > 0 ? 1 : 0) }
                .accessibilityHidden(count == 0)
                .accessibilityAddTraits(.updatesFrequently)
                .padding(.top, Metrics.spaceXS)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Logic
extension LoadingScreen {
    private var statusTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .offset(y: Metrics.cascadeOffset))
    }
    
    private func showStatus() async {
        guard isRestoring else {
            isStatusShown = false
            return
        }
        
        guard (try? await Task.sleep(for: Metrics.statusDelay)) != nil else { return }
        withAnimation(.cascade) { isStatusShown = true }
        AccessibilityNotification.Announcement(title).post()
    }
}
