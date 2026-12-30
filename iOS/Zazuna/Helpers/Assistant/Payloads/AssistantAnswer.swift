//
//  AssistantAnswer.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct AssistantAnswer: Codable, Sendable, Equatable {
    var text: String
    var points: [AssistantPoint]
    var values: [String: FactValue]
    var describes: [UUID]
}
