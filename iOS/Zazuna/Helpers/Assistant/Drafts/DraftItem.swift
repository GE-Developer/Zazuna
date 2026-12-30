//
//  DraftItem.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct DraftItem: Identifiable, Equatable, Sendable {
    var type: DraftType
    var record: DraftRecord
    var marks: Set<AIField>
    var needsGoal = false
    var duplicate: String?
    
    let id: UUID
    
    init(type: DraftType, record: DraftRecord, marks: Set<AIField>, needsGoal: Bool = false) {
        self.type = type
        self.record = record
        self.marks = marks
        self.needsGoal = needsGoal
        id = record.id ?? UUID()
    }
}
