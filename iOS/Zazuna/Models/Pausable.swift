//
//  Pausable.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

protocol Pausable {
    var isArchived: Bool { get set }
    var pauses: [PausePeriod] { get set }
}

extension Pausable {
    @MainActor
    var activityTitle: String {
        isArchived ? L10n("PaymentDetail.markActive") : L10n("PaymentDetail.markInactive")
    }
    
    var pausedSince: Date? {
        isArchived ? pauses.last?.start : nil
    }
    
    func isPaused(on date: Date) -> Bool {
        pauses.contains { $0.contains(date) }
    }
    
    mutating func togglePause(today: Date, from start: Date? = nil) {
        let day = Calendar.zazuna.startOfDay(for: today)
        
        if !isArchived {
            pauses.append(PausePeriod(start: start ?? day))
        } else if let upcoming = pauses.last, upcoming.start > day {
            pauses.removeLast()
        } else if let last = pauses.indices.last {
            pauses[last].end = day
        }
        
        isArchived.toggle()
    }
}
