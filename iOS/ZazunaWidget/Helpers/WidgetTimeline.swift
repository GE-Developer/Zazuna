//
//  WidgetTimeline.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

@MainActor
struct WidgetTimeline {
    var store = WidgetStore()
    var calendar = Calendar.zazuna
    
    private let days = 7
    
    nonisolated init() {}
    
    func entry(at date: Date) -> WidgetEntry {
        entry(at: date, snapshot: prepared())
    }
    
    func entries(from now: Date) -> [WidgetEntry] {
        let snapshot = prepared()
        let start = calendar.startOfDay(for: now)
        let midnights = (1...days).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
        
        return ([now] + midnights).map { entry(at: $0, snapshot: snapshot) }
    }
    
    private func entry(at date: Date, snapshot: WidgetSnapshot?) -> WidgetEntry {
        WidgetEntry(date: date, content: content(of: snapshot, on: date))
    }
    
    private func content(of snapshot: WidgetSnapshot?, on date: Date) -> WidgetContent {
        guard let snapshot else { return .empty }
        guard snapshot.isPremium(on: date) else { return .locked }
        
        return .schedule(WidgetSchedule(today: date, baseCode: snapshot.baseCode, dues: snapshot.dues, spends: snapshot.spends, balance: snapshot.balance))
    }
    
    private func prepared() -> WidgetSnapshot? {
        guard let snapshot = store.load() else { return nil }
        
        LanguageManager.shared.currentLanguageID = snapshot.languageID
        AccentColorManager.shared.currentColor = snapshot.accentColor
        RemoteImageStore.shared.restoreSaved(snapshot.pictureURLs)
        
        return snapshot
    }
}
