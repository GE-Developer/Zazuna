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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.isSheetContent) private var isSheetContent
    @Environment(\.isMeshPreview) private var isMeshPreview
    
    let glow: [Color]
    var field = PolyField.screen
    
    @State private var id = UUID()
    @State private var stageClock = MeshClock()
    @State private var isVisible = false
    
    private let motion = MotionManager.shared
    private let router = AppRouter.shared
    
    var body: some View {
        content
            .ignoresSafeArea()
            .accessibilityHidden(true)
            .onAppear { isVisible = true }
            .onDisappear {
                isVisible = false
                clock.setRunning(false, id: id)
            }
            .onChange(of: hasMesh && isVisible, initial: true) { _, isShown in
                if isShown {
                    clock.begin()
                }
            }
            .onChange(of: isRunning, initial: true) { clock.setRunning(isRunning, id: id) }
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
            mesh(at: .now)
        }
    }
    
    private func mesh(at date: Date) -> some View {
        PolyMeshView(
            colors: glow,
            field: field,
            time: clock.time(at: date),
            assembly: isStatic ? 1 : clock.assembly(at: date)
        )
        .drawingGroup()
    }
}

// MARK: - Logic
extension ScreenBackground {
    private var clock: MeshClock {
        isSheetContent ? stageClock : .shared
    }
    
    private var hasMesh: Bool {
        !glow.isEmpty && (!isSheetContent || field == .paywall || isMeshPreview) && contrast == .standard && !reduceTransparency && motion.backgroundIntensity > 0
    }
    
    private var isStatic: Bool {
        reduceMotion || !motion.canAnimateBackground
    }
    
    private var isCovered: Bool {
        !isSheetContent && (router.isShowingSheet || router.isShowingAssistant)
    }
    
    private var isRunning: Bool {
        hasMesh && isVisible && !isStatic && !isCovered && scenePhase == .active
    }
}
