//
//  PreferenceSync.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
final class PreferenceSync {
    private var isApplying = false
    
    static let shared = PreferenceSync()
    
    private let theme = "data.theme"
    private let accentColor = "data.accentColor"
    private let haptics = "data.isHapticsOn"
    private let backgroundAnimation = "data.isBackgroundAnimated"
    private let backgroundIntensity = "data.backgroundIntensity"
    
    private init() {}
    
    func start() {
        ThemeManager.shared.onChange = { [weak self] in self?.record(\.theme) }
        AccentColorManager.shared.onChange = { [weak self] in self?.record(\.accentColor) }
        HapticsManager.shared.onChange = { [weak self] in self?.record(\.haptics) }
        MotionManager.shared.onAnimationChange = { [weak self] in self?.record(\.backgroundAnimation) }
        MotionManager.shared.onIntensityChange = { [weak self] in self?.record(\.backgroundIntensity) }
    }
    
    private func record(_ key: KeyPath<PreferenceSync, String>) {
        guard !isApplying else { return }
        SyncManager.shared.settingsChanged([self[keyPath: key]])
    }
}

// MARK: - Sync
extension PreferenceSync: SyncSettings {
    var syncFields: [String: SyncValue] {
        let motion = MotionManager.shared
        return [
            theme: .string(ThemeManager.shared.theme.id),
            accentColor: .string(AccentColorManager.shared.currentColor.id),
            haptics: .bool(HapticsManager.shared.isHapticsOn),
            backgroundAnimation: .bool(motion.isBackgroundAnimated),
            backgroundIntensity: .double(motion.backgroundIntensity)
        ]
    }
    
    func applySync(_ fields: [String: SyncValue]) {
        isApplying = true
        defer { isApplying = false }
        
        if let value = fields[theme]?.string, let theme = AppTheme(rawValue: value) {
            ThemeManager.shared.theme = theme
        }
        
        if let value = fields[accentColor]?.string, let color = AccentColor(rawValue: value) {
            AccentColorManager.shared.currentColor = color
        }
        
        if let value = fields[haptics]?.bool {
            HapticsManager.shared.isHapticsOn = value
        }
        
        if let value = fields[backgroundAnimation]?.bool {
            MotionManager.shared.isBackgroundAnimated = value
        }
        
        if let value = fields[backgroundIntensity]?.number {
            MotionManager.shared.backgroundIntensity = value
        }
    }
}
