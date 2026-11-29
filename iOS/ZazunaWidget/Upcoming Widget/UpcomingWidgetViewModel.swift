//
//  UpcomingWidgetViewModel.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct UpcomingWidgetViewModel {
    var next: DueItem? { items.first }
    
    var leftTitle: String {
        CostMode.stillToPay.title(for: .month)
    }
    
    var leftShortTitle: String {
        L10n("Widget.left.short")
    }
    
    var leftAmount: MoneyStrings {
        factory.money(progress.left.amount, code: schedule.baseCode)
    }
    
    var fraction: Double { progress.fraction }
    
    var progressText: String? {
        if let excludedText = progress.left.excludedText { return excludedText }
        guard progress.totalCount > 0 else { return nil }
        
        return String(format: L10n("Widget.progress"), progress.paidCount, progress.totalCount)
    }
    
    var countText: String {
        "\(progress.paidCount)/\(progress.totalCount)"
    }
    
    var hasProgress: Bool {
        progress.totalCount > 0
    }
    
    let items: [DueItem]
    let paymentsURL = DeepLink.payments.url
    
    private let progress: MonthProgress
    private let schedule: WidgetSchedule
    private let factory: DueItemFactory
    private let limit = 5
    
    init(schedule: WidgetSchedule) {
        self.schedule = schedule
        
        let factory = DueItemFactory(schedule: schedule)
        self.factory = factory
        items = schedule.upcoming.prefix(limit).compactMap { factory.item(for: $0) }
        progress = schedule.monthProgress
    }
}
