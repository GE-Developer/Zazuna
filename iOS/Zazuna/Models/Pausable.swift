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
    func isPaused(on date: Date) -> Bool {
        pauses.contains { $0.contains(date) }
    }
    
    mutating func togglePause(today: Date) {
        let day = Calendar.zazuna.startOfDay(for: today)
        
        if !isArchived {
            pauses.append(PausePeriod(start: day))
        } else if let last = pauses.indices.last {
            pauses[last].end = day
        }
        
        isArchived.toggle()
    }
}
