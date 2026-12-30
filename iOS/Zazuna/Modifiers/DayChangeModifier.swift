//
//  DayChangeModifier.swift
//  Zazuna
//
//  Created by GE-Developer
//

import SwiftUI

struct DayChangeModifier: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    
    @State private var timeZone = TimeZoneObserver.shared
    
    let action: @MainActor () -> Void
    
    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase) { _, phase in
                guard phase == .active else { return }
                action()
            }
            .onChange(of: timeZone.revision) { action() }
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
                action()
            }
    }
}
