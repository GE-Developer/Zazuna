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
    
    static let shared = CostSettings()
    
    private let defaults = UserDefaults.standard
    private let modeKey = AppStorageKey.costMode.key
    private let periodKey = AppStorageKey.costPeriod.key
    private let incomePeriodKey = AppStorageKey.incomePeriod.key
    
    private init() {
        mode = CostMode(rawValue: defaults.string(forKey: modeKey) ?? "") ?? .timeAdjusted
        period = CostPeriod(rawValue: defaults.string(forKey: periodKey) ?? "") ?? .month
        incomePeriod = CostPeriod(rawValue: defaults.string(forKey: incomePeriodKey) ?? "") ?? .month
    }
}
