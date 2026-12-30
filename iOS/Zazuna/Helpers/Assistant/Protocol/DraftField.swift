//
//  DraftField.swift
//  Zazuna
//
//  Created by GE-Developer
//

enum DraftField: String, CodingKey, Codable, Sendable {
    case type
    case title
    case note
    case amount
    case saved
    case currency
    case date
    case endDate = "end_date"
    case deadline
    case dueDate = "due_date"
    case cycle
    case category
    case code
    case goal
    case asset
    case debt
    case direction
    case reminder
    case unsure
}
