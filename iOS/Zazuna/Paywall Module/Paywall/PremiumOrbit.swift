//
//  PremiumOrbit.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct PremiumOrbit: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    
    private let motion = MotionManager.shared
    private let items = PremiumOrbitItem.allCases
    private let height: CGFloat = 204
    
    var body: some View {
        content
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }
}

// MARK: - Builder
extension PremiumOrbit {
    private var content: some View {
        ZStack {
            layer(isFront: false)
            center
            layer(isFront: true)
        }
    }
    
    private var center: some View {
        BrandLogo(size: 112, isHero: true)
    }
    
    private func layer(isFront: Bool) -> some View {
        TimelineView(.animation(paused: isPaused)) { timeline in
            ZStack {
                ForEach(items) { item in
                    let orbit = OrbitPoint(index: item.rawValue, count: items.count, time: timeline.date.timeIntervalSinceReferenceDate)
                    
                    if orbit.isInFront == isFront {
                        tile(item, orbit: orbit)
                    }
                }
            }
        }
    }
    
    private func tile(_ item: PremiumOrbitItem, orbit: OrbitPoint) -> some View {
        Image.system.orbit(item)
            .font(.system(size: 20, weight: .semibold))
            .foregroundStyle(Color.zazuna.white)
            .frame(width: 46, height: 46)
            .background(Color.zazuna.orbit(item), in: .rect(cornerRadius: 13))
            .scaleEffect(orbit.scale)
            .opacity(orbit.opacity)
            .offset(x: orbit.x * 150, y: orbit.y * 70)
    }
}

// MARK: - Logic
extension PremiumOrbit {
    private var isPaused: Bool {
        reduceMotion || !motion.canAnimateBackground || scenePhase != .active
    }
}
