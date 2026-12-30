//
//  CostSettings.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class CostSettings {
    var mode: CostMode {
        didSet { defaults.set(mode.rawValue, forKey: modeKey) }
    }
    
    var period: CostPeriod {
        didSet { defaults.set(period.rawValue, forKey: periodKey) }
    }
    
    var incomePeriod: CostPeriod {
        didSet { defaults.set(incomePeriod.rawValue, forKey: incomePeriodKey) }
    }
    
    var activeMode: CostMode {
        period.modes.contains(mode) ? mode : .stillToPay
    }
    
    private let defaults: UserDefaults
    private let modeKey = AppStorageKey.costMode.key
    private let periodKey = AppStorageKey.costPeriod.key
    private let incomePeriodKey = AppStorageKey.incomePeriod.key
    
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mode = CostMode(rawValue: defaults.string(forKey: modeKey) ?? "") ?? .timeAdjusted
        period = CostPeriod(rawValue: defaults.string(forKey: periodKey) ?? "") ?? .month
        incomePeriod = CostPeriod(rawValue: defaults.string(forKey: incomePeriodKey) ?? "") ?? .month
    }
}

// MARK: - Shared
extension CostSettings {
    static var shared: CostSettings {
        AppDependencies.scoped?.costs ?? live
    }
    
    private static let live = CostSettings()
}
