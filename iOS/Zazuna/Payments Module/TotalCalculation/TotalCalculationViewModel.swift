//
//  TotalCalculationViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
@Observable
final class TotalCalculationViewModel {
    var period: CostPeriod {
        get { scope == .payments ? settings.period : settings.incomePeriod }
        set {
            switch scope {
            case .payments: settings.period = newValue
            case .income: settings.incomePeriod = newValue
            }
        }
    }
    
    var modes: [CostMode] {
        scope == .payments ? settings.period.modes : [.timeAdjusted]
    }
    
    var title: String {
        L10n("TotalCalculation.title")
    }
    
    private var incomeMessage: String {
        switch period {
        case .day: L10n("TotalCalculation.income.day")
        case .week: L10n("TotalCalculation.income.week")
        case .month: L10n("TotalCalculation.income.month")
        case .year: L10n("TotalCalculation.income.year")
        }
    }
    
    private let scope: TotalScope
    private let settings = CostSettings.shared
    private let haptics = HapticsManager.shared
    
    init(scope: TotalScope) {
        self.scope = scope
    }
    
    func isSelected(_ mode: CostMode) -> Bool {
        scope == .income || settings.activeMode == mode
    }
    
    func select(_ mode: CostMode) {
        guard scope == .payments else { return }
        
        settings.mode = mode
        haptics.selectionChanged()
    }
    
    func message(for mode: CostMode) -> String {
        scope == .payments ? mode.message(for: period) : incomeMessage
    }
}
