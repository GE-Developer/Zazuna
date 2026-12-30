//
//  CostMode.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum CostMode: String, Codable, CaseIterable, Identifiable {
    case timeAdjusted
    case stillToPay
    case billedSoFar
    
    var id: String { rawValue }
    
    @MainActor
    var title: String {
        switch self {
        case .timeAdjusted: L10n("CostMode.timeAdjusted")
        case .stillToPay: L10n("CostMode.stillToPay")
        case .billedSoFar: L10n("CostMode.billedSoFar")
        }
    }
    
    @MainActor
    func title(for period: CostPeriod) -> String {
        switch (self, period) {
        case (.timeAdjusted, .day): L10n("CostMode.timeAdjusted.day.title")
        case (.stillToPay, .day), (.billedSoFar, .day): L10n("CostMode.stillToPay.day.title")
        case (.timeAdjusted, .week): L10n("CostMode.timeAdjusted.week.title")
        case (.timeAdjusted, .month): L10n("CostMode.timeAdjusted.month.title")
        case (.timeAdjusted, .year): L10n("CostMode.timeAdjusted.year.title")
        case (.stillToPay, .week): L10n("CostMode.stillToPay.week.title")
        case (.stillToPay, .month): L10n("CostMode.stillToPay.month.title")
        case (.stillToPay, .year): L10n("CostMode.stillToPay.year.title")
        case (.billedSoFar, .week): L10n("CostMode.billedSoFar.week.title")
        case (.billedSoFar, .month): L10n("CostMode.billedSoFar.month.title")
        case (.billedSoFar, .year): L10n("CostMode.billedSoFar.year.title")
        }
    }
    
    @MainActor
    func message(for period: CostPeriod) -> String {
        switch (self, period) {
        case (.timeAdjusted, .day): L10n("CostMode.timeAdjusted.day")
        case (.stillToPay, .day), (.billedSoFar, .day): L10n("CostMode.stillToPay.day")
        case (.timeAdjusted, .week): L10n("CostMode.timeAdjusted.week")
        case (.timeAdjusted, .month): L10n("CostMode.timeAdjusted.month")
        case (.timeAdjusted, .year): L10n("CostMode.timeAdjusted.year")
        case (.stillToPay, .week): L10n("CostMode.stillToPay.week")
        case (.stillToPay, .month): L10n("CostMode.stillToPay.month")
        case (.stillToPay, .year): L10n("CostMode.stillToPay.year")
        case (.billedSoFar, .week): L10n("CostMode.billedSoFar.week")
        case (.billedSoFar, .month): L10n("CostMode.billedSoFar.month")
        case (.billedSoFar, .year): L10n("CostMode.billedSoFar.year")
        }
    }
}
