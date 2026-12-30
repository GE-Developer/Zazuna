//
//  ChangeLine.swift
//  Zazuna
//
//  Created by GE-Developer
//

struct ChangeLine: Codable, Sendable, Equatable {
    var field: ChangeField
    var before: FactValue?
    var after: FactValue?
}
