//
//  ScreenBackground.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct ScreenBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.isPresented) private var isPresented
    @Environment(\.isSheetContent) private var isSheetContent
    
    let glow: [Color]
    var field = PolyField.screen
    
    @State private var start = Date.now
    @State private var pausedAt: Date? = .now
    @State private var pausedTime: TimeInterval = 0
    @State private var isVisible = false
    
    private let motion = MotionManager.shared
    private let router = AppRouter.shared
    
    var body: some View {
        content
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .onAppear { isVisible = true }
            .onDisappear { isVisible = false }
            .onChange(of: isRunning, initial: true) { clockChanged() }
    }
}

// MARK: - Builder
extension ScreenBackground {
    private var content: some View {
        Color.zazuna.background
            .overlay {
                if hasMesh {
                    facets
                        .opacity(motion.backgroundIntensity)
                }
            }
    }
    
    @ViewBuilder
    private var facets: some View {
        if isRunning {
            TimelineView(.animation(minimumInterval: 1 / 20)) { timeline in
                mesh(at: timeline.date)
            }
        } else {
            mesh(at: pausedAt ?? start)
        }
    }
    
    private func mesh(at date: Date) -> some View {
        PolyMeshView(
            colors: glow,
            field: field,
            time: date.timeIntervalSinceReferenceDate - pausedTime,
            assembly: isStatic ? 1 : PolyMesh.assembly(since: start, at: date)
        )
        .drawingGroup()
    }
}

// MARK: - Logic
extension ScreenBackground {
    private var hasMesh: Bool {
        !glow.isEmpty && (field == .paywall || !isSheetContent) && contrast == .standard && motion.backgroundIntensity > 0
    }
    
    private var isStatic: Bool {
        reduceMotion || !motion.canAnimateBackground
    }
    
    private var isCovered: Bool {
        !isPresented && router.isShowingSheet
    }
    
    private var isRunning: Bool {
        hasMesh && isVisible && !isStatic && !isCovered && scenePhase == .active
    }
    
    private func clockChanged() {
        if isRunning {
            pausedTime += pausedAt.map { Date.now.timeIntervalSince($0) } ?? 0
            pausedAt = nil
        } else if pausedAt == nil {
            pausedAt = .now
        }
    }
}
