//
//  WidgetProvider.swift
//  Zazuna
//
//  Created by GE-Developer
//

import WidgetKit

struct WidgetProvider: TimelineProvider {
    private let sample = WidgetSample()
    private let timeline = WidgetTimeline()
    
    func placeholder(in context: Context) -> WidgetEntry {
        sample.entry(at: .now) { $0.rawValue }
    }
    
    func getSnapshot(in context: Context, completion: @escaping @Sendable (WidgetEntry) -> Void) {
        let isPreview = context.isPreview
        
        Task { @MainActor in
            let entry = isPreview ? sample.entry(at: .now) { $0.title } : timeline.entry(at: .now)
            completion(entry)
        }
    }
    
    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<WidgetEntry>) -> Void) {
        Task { @MainActor in
            completion(Timeline(entries: timeline.entries(from: .now), policy: .atEnd))
        }
    }
}
