//
//  HapticsManager.swift
//  Zazuna
//
//  Created by GE-Developer
//

import CoreHaptics
import Foundation
#if canImport(UIKit)
import UIKit
#endif

@MainActor
@Observable
final class HapticsManager {
    @ObservationIgnored var onChange: (() -> Void)?
    @ObservationIgnored private var lastFailure = Date.distantPast
    
    var isHapticsOn: Bool {
        didSet {
            defaults.set(isHapticsOn, forKey: key)
            onChange?()
        }
    }
    
    static let shared = HapticsManager()
    
    let isSupported = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    
    private let defaults = UserDefaults.standard
    private let key = AppStorageKey.haptics.key
    private let failureGap: TimeInterval = 0.6
    
    private init() {
        isHapticsOn = defaults.object(forKey: key) as? Bool ?? true
    }
    
    func play(_ haptic: Haptic) {
        guard isHapticsOn else { return }
        #if canImport(UIKit)
        switch haptic {
        case .selection: UISelectionFeedbackGenerator().selectionChanged()
        case .light: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .heavy: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        case .warning: UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case .error: UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        #endif
    }
    
    func failure() {
        let now = Date.now
        guard now.timeIntervalSince(lastFailure) > failureGap else { return }
        
        lastFailure = now
        play(.error)
    }
}
