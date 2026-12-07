//
//  MotionManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class MotionManager {
    @ObservationIgnored var onAnimationChange: (() -> Void)?
    @ObservationIgnored var onIntensityChange: (() -> Void)?
    
    var isBackgroundAnimated: Bool {
        didSet {
            defaults.set(isBackgroundAnimated, forKey: key)
            onAnimationChange?()
        }
    }
    
    var backgroundIntensity: Double {
        didSet {
            defaults.set(backgroundIntensity, forKey: intensityKey)
            onIntensityChange?()
        }
    }
    
    var canAnimateBackground: Bool {
        isBackgroundAnimated && !isLowPowerMode
    }
    
    private(set) var isLowPowerMode: Bool
    
    static let shared = MotionManager()
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.backgroundAnimation.key
    private let intensityKey = AppStorageKey.backgroundIntensity.key
    
    private init() {
        isBackgroundAnimated = defaults.object(forKey: key) as? Bool ?? true
        backgroundIntensity = defaults.object(forKey: intensityKey) as? Double ?? 1
        isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
        
        Task { await observePowerMode() }
    }
    
    private func observePowerMode() async {
        let changes = NotificationCenter.default
            .notifications(named: .NSProcessInfoPowerStateDidChange)
            .map { _ in ProcessInfo.processInfo.isLowPowerModeEnabled }
        
        for await isLowPowerMode in changes {
            self.isLowPowerMode = isLowPowerMode
        }
    }
}
